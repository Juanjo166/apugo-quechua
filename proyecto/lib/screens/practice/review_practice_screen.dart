import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/lesson_data.dart';
import '../../widgets/button_3d.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../widgets/achievement_unlocked_dialog.dart';
import '../../widgets/practice_xp_notice.dart';

class ReviewPracticeScreen extends StatefulWidget {
  const ReviewPracticeScreen({super.key});

  @override
  State<ReviewPracticeScreen> createState() => _ReviewPracticeScreenState();
}

class _ReviewPracticeScreenState extends State<ReviewPracticeScreen>
    with TickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  final AudioService _audioService = AudioService();
  late List<Map<String, dynamic>> questions;

  int currentQuestion = 0;
  int score = 0;
  int correctAnswers = 0;
  String? selectedAnswer;
  bool showResult = false;
  bool isCompleted = false;

  /// XP realmente concedido tras el tope diario. Null hasta que se guarda.
  PracticeXpResult? _xpResult;
  bool _isSavingProgress = false;
  String? _saveError;

  // Para ejercicios de ordenar oraciones
  List<String> selectedWords = [];
  List<String> availableWords = [];

  late AnimationController _progressController;
  Animation<double>? _progressAnimation;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _updateProgress();
  }

  void _loadQuestions() {
    // Combinar preguntas de todas las lecciones
    List<Map<String, dynamic>> allQuestions = [];
    for (int i = 1; i <= 20; i++) {
      allQuestions.addAll(LessonData.getQuestions(i));
    }
    // Mezclar y tomar 15 preguntas aleatorias
    allQuestions.shuffle(Random());
    questions = allQuestions.take(15).toList();
    _setupCurrentQuestion();
  }

  void _setupCurrentQuestion() {
    final q = questions[currentQuestion];
    if (q['type'] == 'sentence') {
      final words = LessonData.getSentenceWords(q);
      words.shuffle(Random());
      availableWords = words;
      selectedWords = [];
    }
  }

  void _updateProgress() {
    _progressAnimation = Tween<double>(
      begin: _progressAnimation?.value ?? 0,
      end: (currentQuestion + 1) / questions.length,
    ).animate(CurvedAnimation(
      parent: _progressController,
      curve: Curves.easeOut,
    ));
    _progressController.forward(from: 0);
  }

  void _checkAnswer(String answer) {
    if (showResult || isCompleted) return;

    HapticFeedback.mediumImpact();
    final isCorrect = answer == questions[currentQuestion]['correct'];

    // Reproducir sonido
    if (isCorrect) {
      _audioService.playCorrect();
    } else {
      _audioService.playWrong();
    }

    setState(() {
      selectedAnswer = answer;
      showResult = true;
      if (isCorrect) {
        score += 15;
        correctAnswers++;
      }
    });
  }

  void _checkSentenceAnswer() {
    if (showResult || isCompleted) return;

    HapticFeedback.mediumImpact();
    final sentence = selectedWords.join(' ');
    final isCorrect = sentence == questions[currentQuestion]['correct'];

    // Reproducir sonido
    if (isCorrect) {
      _audioService.playCorrect();
    } else {
      _audioService.playWrong();
    }

    setState(() {
      selectedAnswer = sentence;
      showResult = true;
      if (isCorrect) {
        score += 15;
        correctAnswers++;
      }
    });
  }

  void _selectWord(String word) {
    if (showResult) return;
    HapticFeedback.lightImpact();
    setState(() {
      availableWords.remove(word);
      selectedWords.add(word);
    });
  }

  void _removeWord(String word) {
    if (showResult) return;
    HapticFeedback.lightImpact();
    setState(() {
      selectedWords.remove(word);
      availableWords.add(word);
    });
  }

  void _nextQuestion() {
    if (_isSavingProgress) return;

    if (currentQuestion < questions.length - 1) {
      setState(() {
        currentQuestion++;
        selectedAnswer = null;
        showResult = false;
        _setupCurrentQuestion();
      });
      _updateProgress();
    } else {
      // Terminó todas las preguntas
      setState(() {
        isCompleted = true;
      });
      _saveProgress();
    }
  }

  Future<void> _saveProgress() async {
    if (_isSavingProgress || score <= 0) return;

    setState(() {
      _isSavingProgress = true;
      _saveError = null;
    });

    late final PracticeXpResult result;
    try {
      result = await _firestoreService.completePracticeSession(
        lessonNumber: 99, // Práctica repaso
        xpEarned: score,
      );
    } catch (e) {
      debugPrint('Error guardando progreso: $e');
      if (mounted) {
        setState(() {
          _isSavingProgress = false;
          _saveError = 'No pudimos guardar tu XP. Revisa tu conexión.';
        });
      }
      return;
    }

    if (!mounted) return;
    setState(() {
      _xpResult = result;
      _isSavingProgress = false;
    });

    try {
      await _firestoreService.incrementPracticeCompleted();
      final newAchievements =
          await _firestoreService.checkAndUnlockAchievements();
      if (newAchievements.isNotEmpty && mounted) {
        await AchievementUnlockedDialog.showMultiple(context, newAchievements);
      }
    } catch (e) {
      debugPrint('Error actualizando datos secundarios de práctica: $e');
    }
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isCompleted) {
      return _buildCompletedScreen();
    }

    final q = questions[currentQuestion];
    final lessonInfo = _getLessonInfo(q);

    return Scaffold(
      backgroundColor:
          context.scaffoldBg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => _showExitDialog(),
        ),
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedBuilder(
              animation: _progressController,
              builder: (context, child) {
                return LinearProgressIndicator(
                  value: _progressAnimation?.value ?? 0,
                  backgroundColor: Colors.white.withValues(alpha: 0.3),
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                );
              },
            ),
            const SizedBox(height: 4),
            Text(
              '${currentQuestion + 1} / ${questions.length}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.bolt, color: Colors.amber, size: 18),
                Text(
                  '$score',
                  style: const TextStyle(
                    color: AppColors.success,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ResponsiveBody(
        maxWidth: 600,
        child: Column(
          children: [
            // Indicador de lección
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              color: AppColors.successContainer,
              child: Row(
                children: [
                  Text(
                    lessonInfo['icon'],
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    lessonInfo['title'],
                    style: const TextStyle(
                      color: AppColors.onSuccessContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Emoji de pregunta
                    Center(
                      child: Text(
                        q['image'] ?? '❓',
                        style: const TextStyle(fontSize: 70),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Pregunta
                    Text(
                      q['question'],
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    // Opciones según tipo de pregunta
                    if (q['type'] == 'sentence')
                      _buildSentenceExercise(q)
                    else
                      Expanded(
                        child: ListView(
                          children: q['options']
                              .map<Widget>((opt) => _buildOption(
                                    opt,
                                    q['correct'],
                                  ))
                              .toList(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Panel inferior
            _buildBottomPanel(),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> _getLessonInfo(Map<String, dynamic> question) {
    // Buscar a qué lección pertenece esta pregunta
    for (var lesson in LessonData.lessons) {
      final lessonQuestions = LessonData.getQuestions(lesson['id']);
      if (lessonQuestions.any((q) => q['question'] == question['question'])) {
        return {
          'icon': lesson['icon'],
          'title': lesson['title'],
        };
      }
    }
    return {'icon': '📚', 'title': 'Repaso'};
  }

  Widget _buildOption(String text, String correct) {
    bool isSelected = selectedAnswer == text;
    bool isCorrect = text == correct;

    Color bgColor = context.cardColor;
    Color borderColor = context.borderColor;

    if (showResult && isCorrect) {
      bgColor = AppColors.successLight;
      borderColor = AppColors.success;
    } else if (showResult && isSelected && !isCorrect) {
      bgColor = AppColors.errorLight;
      borderColor = AppColors.error;
    } else if (isSelected) {
      bgColor = AppColors.successContainer;
      borderColor = AppColors.success;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: showResult ? null : () => _checkAnswer(text),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 2),
            boxShadow: [
              BoxShadow(
                color: borderColor,
                offset: const Offset(0, 3),
                blurRadius: 0,
              )
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? AppColors.onSuccessContainer
                        : context.textPrimary,
                  ),
                ),
              ),
              if (showResult && isCorrect)
                const Icon(Icons.check_circle, color: AppColors.success),
              if (showResult && isSelected && !isCorrect)
                const Icon(Icons.cancel, color: AppColors.error),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSentenceExercise(Map<String, dynamic> q) {
    final isCorrect = selectedWords.join(' ') == q['correct'];

    return Expanded(
      child: Column(
        children: [
          // Área de respuesta (palabras seleccionadas)
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: showResult
                  ? (isCorrect ? AppColors.successLight : AppColors.errorLight)
                  : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: showResult
                    ? (isCorrect ? AppColors.success : AppColors.error)
                    : context.borderColor,
                width: 2,
              ),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: selectedWords
                  .map((word) => GestureDetector(
                        onTap: showResult ? null : () => _removeWord(word),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [
                              BoxShadow(
                                color: AppColors.onSuccessContainer,
                                offset: Offset(0, 3),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          child: Text(
                            word,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 20),
          // Palabras disponibles
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: availableWords
                .map((word) => GestureDetector(
                      onTap: showResult ? null : () => _selectWord(word),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: context.borderColor, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: context.borderColor,
                              offset: const Offset(0, 3),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        child: Text(
                          word,
                          style: TextStyle(
                            color: context.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const Spacer(),
          // Botón comprobar
          if (!showResult && selectedWords.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: Button3D(
                text: 'COMPROBAR',
                color: AppColors.success,
                onPressed: _checkSentenceAnswer,
              ),
            ),
          if (showResult)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    isCorrect ? AppColors.successLight : AppColors.errorLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    isCorrect ? Icons.check_circle : Icons.cancel,
                    color: isCorrect ? AppColors.success : AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isCorrect ? '¡Correcto!' : 'Respuesta: ${q['correct']}',
                      style: TextStyle(
                        color: isCorrect ? AppColors.success : AppColors.error,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomPanel() {
    if (!showResult) return const SizedBox.shrink();

    final q = questions[currentQuestion];
    final isCorrect = selectedAnswer == q['correct'] ||
        (q['type'] == 'sentence' && selectedWords.join(' ') == q['correct']);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isCorrect ? AppColors.successLight : AppColors.errorLight,
        border: Border(
          top: BorderSide(
            color: isCorrect ? AppColors.success : AppColors.error,
            width: 2,
          ),
        ),
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: Button3D(
            text: currentQuestion < questions.length - 1
                ? 'CONTINUAR'
                : 'FINALIZAR',
            color: isCorrect ? AppColors.success : AppColors.error,
            onPressed: _nextQuestion,
          ),
        ),
      ),
    );
  }

  void _showExitDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('¿Salir del repaso?'),
        content: const Text('Perderás tu progreso actual.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Salir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedScreen() {
    final percentage = (correctAnswers / questions.length * 100).round();
    final isPerfect = correctAnswers == questions.length;

    return Scaffold(
      backgroundColor: isPerfect ? Colors.amber : AppColors.success,
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 600,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  isPerfect ? '🏆' : '🎉',
                  style: const TextStyle(fontSize: 80),
                ),
                const SizedBox(height: 24),
                Text(
                  isPerfect ? '¡Perfecto!' : '¡Repaso Completado!',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  isPerfect
                      ? '¡Sin errores! Eres increíble 🌟'
                      : 'Sigue practicando para mejorar',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatItem(
                            icon: Icons.bolt,
                            value: _isSavingProgress
                                ? '...'
                                : '${_xpResult?.grantedXp ?? 0}',
                            label: 'XP Ganado',
                            color: Colors.amber,
                          ),
                          Container(
                            width: 1,
                            height: 50,
                            color: context.dividerClr,
                          ),
                          _buildStatItem(
                            icon: Icons.check_circle,
                            value: '$correctAnswers/${questions.length}',
                            label: 'Correctas',
                            color: AppColors.success,
                          ),
                          Container(
                            width: 1,
                            height: 50,
                            color: context.dividerClr,
                          ),
                          _buildStatItem(
                            icon: Icons.percent,
                            value: '$percentage%',
                            label: 'Precisión',
                            color: Colors.blue,
                          ),
                        ],
                      ),
                      PracticeXpCapNotice(result: _xpResult),
                      PracticeSaveStatus(
                        isSaving: _isSavingProgress,
                        errorMessage: _saveError,
                        onRetry: _saveProgress,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isSavingProgress || _saveError != null
                        ? null
                        : () {
                            setState(() {
                              _loadQuestions();
                              currentQuestion = 0;
                              score = 0;
                              correctAnswers = 0;
                              selectedAnswer = null;
                              showResult = false;
                              isCompleted = false;
                              _xpResult = null;
                              _saveError = null;
                            });
                            _updateProgress();
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor:
                          isPerfect ? Colors.amber.shade700 : AppColors.success,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 4,
                    ),
                    child: const Text(
                      'PRACTICAR DE NUEVO',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _isSavingProgress || _saveError != null
                      ? null
                      : () => Navigator.pop(context),
                  child: const Text(
                    'Volver al menú',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }
}
