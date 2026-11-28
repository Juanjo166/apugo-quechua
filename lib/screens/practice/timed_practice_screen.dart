import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/lesson_data.dart';
import '../../widgets/button_3d.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../widgets/achievement_unlocked_dialog.dart';
import '../../widgets/practice_xp_notice.dart';

class TimedPracticeScreen extends StatefulWidget {
  const TimedPracticeScreen({super.key});

  @override
  State<TimedPracticeScreen> createState() => _TimedPracticeScreenState();
}

class _TimedPracticeScreenState extends State<TimedPracticeScreen>
    with TickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  final AudioService _audioService = AudioService();
  late List<Map<String, dynamic>> allQuestions;
  late List<Map<String, dynamic>> questions;

  int currentQuestion = 0;
  int score = 0;
  int correctAnswers = 0;
  int timeLeft = 60; // 60 segundos
  String? selectedAnswer;
  bool showResult = false;
  bool gameOver = false;
  bool completedAllQuestions = false;
  Timer? _timer;

  /// XP realmente concedido tras el tope diario. Null hasta que se guarda.
  PracticeXpResult? _xpResult;
  bool _isSavingProgress = false;
  String? _saveError;

  // Para ejercicios de ordenar oraciones
  List<String> selectedWords = [];
  List<String> availableWords = [];

  late AnimationController _timerAnimationController;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
    _timerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );
    _startTimer();
  }

  void _loadQuestions() {
    // Combinar preguntas de todas las lecciones
    allQuestions = [];
    for (int i = 1; i <= 20; i++) {
      allQuestions.addAll(LessonData.getQuestions(i));
    }
    // Mezclar y tomar preguntas aleatorias
    allQuestions.shuffle(Random());
    questions = allQuestions.take(20).toList();
    _setupCurrentQuestion();
  }

  void _setupCurrentQuestion() {
    final q = questions[currentQuestion];
    if (q['type'] == 'sentence') {
      // Preparar palabras para ordenar
      final words = LessonData.getSentenceWords(q);
      words.shuffle(Random());
      availableWords = words;
      selectedWords = [];
    }
  }

  void _startTimer() {
    _timerAnimationController.forward();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          timeLeft--;
          if (timeLeft <= 0) {
            _endGame();
          }
        });
      }
    });
  }

  void _endGame() {
    if (gameOver) return;

    _timer?.cancel();
    setState(() {
      gameOver = true;
    });
    _saveProgress();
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
        lessonNumber: 100, // Práctica contrarreloj
        score: score,
        totalQuestions: correctAnswers,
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

  void _checkAnswer(String answer) {
    if (showResult || gameOver) return;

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
        score += 10;
        correctAnswers++;
      }
    });

    // Siguiente pregunta automáticamente
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted && !gameOver) {
        _nextQuestion();
      }
    });
  }

  void _checkSentenceAnswer() {
    if (showResult || gameOver) return;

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
        score += 10;
        correctAnswers++;
      }
    });

    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted && !gameOver) {
        _nextQuestion();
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
    if (currentQuestion < questions.length - 1) {
      setState(() {
        currentQuestion++;
        selectedAnswer = null;
        showResult = false;
        _setupCurrentQuestion();
      });
    } else {
      // Terminó todas las preguntas - finalizar el juego
      completedAllQuestions = true;
      _endGame();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timerAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (gameOver) {
      return _buildGameOverScreen();
    }

    final q = questions[currentQuestion];

    return Scaffold(
      backgroundColor:
          context.isDark ? context.scaffoldBg : Colors.blue.shade50,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        backgroundColor: Colors.blue,
        elevation: 0,
        title: Row(
          children: [
            // Timer
            Expanded(
              child: Container(
                height: 20,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      widthFactor: timeLeft / 60,
                      child: Container(
                        decoration: BoxDecoration(
                          color: timeLeft > 10 ? Colors.white : Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Center(
                      child: Text(
                        '$timeLeft s',
                        style: TextStyle(
                          color: timeLeft > 10 ? Colors.blue : Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Score
            Container(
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
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: ResponsiveBody(
        maxWidth: 600,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Pregunta
                    Center(
                      child: Text(
                        q['image'] ?? '❓',
                        style: const TextStyle(fontSize: 80),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      q['question'],
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 30),
                    // Opciones según tipo de pregunta
                    if (q['type'] == 'sentence')
                      _buildSentenceExercise(q)
                    else
                      ...q['options'].map<Widget>((opt) => _buildOption(
                            opt,
                            q['correct'],
                          )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
      bgColor = Colors.blue.shade50;
      borderColor = Colors.blue;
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
                    color: isSelected ? Colors.blue : context.textPrimary,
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
                            color: Colors.blue,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFF1565C0),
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

  Widget _buildGameOverScreen() {
    return Scaffold(
      backgroundColor: completedAllQuestions ? AppColors.success : Colors.blue,
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 600,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  completedAllQuestions ? '🎉' : '⏱️',
                  style: const TextStyle(fontSize: 80),
                ),
                const SizedBox(height: 24),
                Text(
                  completedAllQuestions
                      ? '¡Práctica Completada!'
                      : '¡Tiempo Agotado!',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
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
                            value: '$correctAnswers',
                            label: 'Correctas',
                            color: AppColors.success,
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
                              timeLeft = 60;
                              selectedAnswer = null;
                              showResult = false;
                              gameOver = false;
                              completedAllQuestions = false;
                              _xpResult = null;
                              _saveError = null;
                            });
                            _timerAnimationController.reset();
                            _startTimer();
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: completedAllQuestions
                          ? AppColors.success
                          : Colors.blue,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 4,
                    ),
                    child: const Text(
                      'JUGAR DE NUEVO',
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
        Icon(icon, color: color, size: 32),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }
}
