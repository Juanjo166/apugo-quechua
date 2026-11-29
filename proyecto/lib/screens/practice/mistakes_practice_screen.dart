import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../data/lesson_data.dart';
import '../../widgets/achievement_unlocked_dialog.dart';
import '../../widgets/loading_states.dart';
import '../../widgets/practice_xp_notice.dart';

class MistakesPracticeScreen extends StatefulWidget {
  const MistakesPracticeScreen({super.key});

  @override
  State<MistakesPracticeScreen> createState() => _MistakesPracticeScreenState();
}

class _MistakesPracticeScreenState extends State<MistakesPracticeScreen>
    with TickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  final AudioService _audioService = AudioService();

  List<Map<String, dynamic>> questions = [];
  int currentQuestion = 0;
  int score = 0;
  int correctAnswers = 0;
  String? selectedAnswer;
  bool showResult = false;
  bool isLoading = true;
  bool isCompleted = false;

  /// XP realmente concedido tras el tope diario. Null hasta que se guarda.
  PracticeXpResult? _xpResult;
  bool _isSavingProgress = false;
  String? _saveError;
  List<String> selectedWords = [];
  List<String> availableWords = [];

  late AnimationController _progressController;
  Animation<double>? _progressAnimation;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _loadMissedQuestions();
  }

  Future<void> _loadMissedQuestions() async {
    final missed = await _firestoreService.getMissedQuestions();

    if (missed.isEmpty) {
      setState(() => isLoading = false);
      return;
    }

    // Mezclar las preguntas
    missed.shuffle(Random());

    setState(() {
      questions = missed;
      isLoading = false;
    });

    _setupCurrentQuestion();
    _updateProgress();
  }

  void _setupCurrentQuestion() {
    if (questions.isEmpty) return;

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
        score += 20;
        correctAnswers++;
        // Eliminar de la lista de errores si responde bien
        _firestoreService
            .removeMissedQuestion(questions[currentQuestion]['id']);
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
        score += 20;
        correctAnswers++;
        _firestoreService
            .removeMissedQuestion(questions[currentQuestion]['id']);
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
      setState(() => isCompleted = true);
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
        lessonNumber: 98, // ID especial para repaso de errores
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

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (isLoading) {
      content = Scaffold(
        backgroundColor: context.scaffoldBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.close, color: context.iconDefault),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: const Center(child: LoadingMascot()),
      );
    } else if (questions.isEmpty) {
      content = _buildEmptyState();
    } else if (isCompleted) {
      content = _buildCompletionScreen();
    } else {
      content = Scaffold(
        backgroundColor: context.scaffoldBg,
        body: SafeArea(
          child: ResponsiveBody(
            maxWidth: 600,
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: _buildQuestionContent(),
                ),
                _buildBottomPanel(),
              ],
            ),
          ),
        ),
      );
    }

    return content;
  }

  Widget _buildEmptyState() {
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: context.iconDefault),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: ResponsiveBody(
          maxWidth: 600,
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(
                    color: AppColors.successContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Text('🎉', style: TextStyle(fontSize: 60)),
                ),
                const SizedBox(height: 24),
                Text(
                  '¡Perfecto!',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'No tienes errores pendientes.\n¡Sigue practicando para mantenerlo así!',
                  style: TextStyle(
                    fontSize: 16,
                    color: context.textSecondary,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 40, vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'VOLVER',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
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

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close, color: Colors.grey),
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnimatedBuilder(
                  animation: _progressController,
                  builder: (context, child) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: _progressAnimation?.value ?? 0,
                        backgroundColor: context.isDark
                            ? Colors.grey.shade700
                            : Colors.grey.shade200,
                        valueColor: const AlwaysStoppedAnimation(Colors.red),
                        minHeight: 12,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 18),
                    const SizedBox(width: 4),
                    Text(
                      '${questions.length - correctAnswers}',
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Indicador de lección
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Lección ${questions[currentQuestion]['lessonNumber']}: ${LessonData.getLessonTitle(questions[currentQuestion]['lessonNumber'])}',
              style: TextStyle(
                color: Colors.orange.shade700,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionContent() {
    final q = questions[currentQuestion];
    final type = q['type'] ?? 'choice';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.refresh, color: Colors.red),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Fallaste esta pregunta ${q['timesWrong']} ${q['timesWrong'] == 1 ? 'vez' : 'veces'}',
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            type == 'sentence'
                ? 'Ordena las palabras:'
                : 'Selecciona la respuesta correcta:',
            style: TextStyle(
              fontSize: 14,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            q['question'],
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 32),
          if (type == 'sentence')
            _buildSentenceExercise()
          else
            _buildChoiceOptions(q),
        ],
      ),
    );
  }

  Widget _buildChoiceOptions(Map<String, dynamic> q) {
    final options = List<String>.from(q['options'] ?? []);

    return Column(
      children: options.map((option) {
        final isSelected = selectedAnswer == option;
        final isCorrect = option == q['correct'];

        Color bgColor = context.cardColor;
        Color borderColor = context.borderColor;
        Color textColor = context.textPrimary;

        if (showResult) {
          if (isCorrect) {
            bgColor = AppColors.successContainer;
            borderColor = AppColors.success;
            textColor = AppColors.onSuccessContainer;
          } else if (isSelected && !isCorrect) {
            bgColor = Colors.red.shade50;
            borderColor = Colors.red;
            textColor = Colors.red.shade700;
          }
        } else if (isSelected) {
          bgColor = Colors.red.shade50;
          borderColor = Colors.red;
        }

        return GestureDetector(
          onTap: showResult ? null : () => _checkAnswer(option),
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 2),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    option,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                ),
                if (showResult && isCorrect)
                  const Icon(Icons.check_circle, color: AppColors.success),
                if (showResult && isSelected && !isCorrect)
                  const Icon(Icons.cancel, color: Colors.red),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSentenceExercise() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Área de respuesta
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 80),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.subtleBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: showResult
                  ? (selectedAnswer == questions[currentQuestion]['correct']
                      ? AppColors.success
                      : Colors.red)
                  : context.borderColor,
              width: 2,
            ),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: selectedWords.map((word) {
              return GestureDetector(
                onTap: () => _removeWord(word),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade300),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withValues(alpha: 0.1),
                        offset: const Offset(0, 2),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Text(
                    word,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 24),
        // Palabras disponibles
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: availableWords.map((word) {
            return GestureDetector(
              onTap: () => _selectWord(word),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      offset: const Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Text(
                  word,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildBottomPanel() {
    final q = questions[currentQuestion];
    final type = q['type'] ?? 'choice';
    final isCorrect = selectedAnswer == q['correct'];

    if (showResult) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isCorrect ? AppColors.successContainer : Colors.red.shade50,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    isCorrect ? Icons.check_circle : Icons.cancel,
                    color: isCorrect ? AppColors.success : Colors.red,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    isCorrect ? '¡Excelente!' : 'Respuesta incorrecta',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isCorrect
                          ? AppColors.onSuccessContainer
                          : Colors.red.shade700,
                    ),
                  ),
                ],
              ),
              if (!isCorrect) ...[
                const SizedBox(height: 8),
                Text(
                  'Respuesta correcta: ${q['correct']}',
                  style: TextStyle(
                    color: Colors.red.shade700,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _nextQuestion,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isCorrect ? AppColors.success : Colors.red,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'CONTINUAR',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Panel para comprobar
    final canCheck =
        type == 'sentence' ? selectedWords.isNotEmpty : selectedAnswer != null;

    return Container(
      padding: const EdgeInsets.all(20),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: canCheck
                ? (type == 'sentence' ? _checkSentenceAnswer : null)
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: canCheck ? Colors.red : Colors.grey.shade300,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              'COMPROBAR',
              style: TextStyle(
                color: canCheck ? Colors.white : Colors.grey.shade500,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompletionScreen() {
    final accuracy = questions.isNotEmpty
        ? ((correctAnswers / questions.length) * 100).round()
        : 0;
    final remainingErrors = questions.length - correctAnswers;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 600,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: accuracy >= 70
                        ? AppColors.successContainer
                        : Colors.orange.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    accuracy >= 70 ? '🎯' : '💪',
                    style: const TextStyle(fontSize: 60),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  accuracy >= 70 ? '¡Muy bien!' : '¡Sigue practicando!',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Has repasado ${questions.length} errores',
                  style: TextStyle(
                    fontSize: 16,
                    color: context.textSecondary,
                  ),
                ),
                const SizedBox(height: 32),
                // Estadísticas
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: context.isDark ? 0.15 : 0.05,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatColumn(
                        icon: Icons.check_circle,
                        value: '$correctAnswers',
                        label: 'Correctas',
                        color: AppColors.success,
                      ),
                      Container(
                          width: 1, height: 50, color: context.dividerClr),
                      _buildStatColumn(
                        icon: Icons.percent,
                        value: '$accuracy%',
                        label: 'Precisión',
                        color: Colors.blue,
                      ),
                      Container(
                          width: 1, height: 50, color: context.dividerClr),
                      _buildStatColumn(
                        icon: Icons.error_outline,
                        value: '$remainingErrors',
                        label: 'Pendientes',
                        color: Colors.red,
                      ),
                    ],
                  ),
                ),
                PracticeXpCapNotice(result: _xpResult),
                PracticeSaveStatus(
                  isSaving: _isSavingProgress,
                  errorMessage: _saveError,
                  onRetry: _saveProgress,
                ),
                const SizedBox(height: 16),
                if (remainingErrors > 0)
                  Text(
                    'Todavía tienes $remainingErrors ${remainingErrors == 1 ? 'error' : 'errores'} por corregir',
                    style: TextStyle(
                      color: Colors.orange.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isSavingProgress || _saveError != null
                        ? null
                        : () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'CONTINUAR',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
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

  Widget _buildStatColumn({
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
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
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
