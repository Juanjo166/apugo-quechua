import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/lesson_data.dart';
import '../../widgets/exercise_ui.dart';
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

  /// Opción marcada antes de pulsar COMPROBAR.
  String? _choice;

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
    // Se anota el título de la lección de origen al cargar, para no
    // recorrer todo el catálogo en cada reconstrucción de la pantalla.
    for (final lesson
        in LessonData.lessons.where((l) => (l['id'] as int) <= 20)) {
      for (final q in LessonData.getQuestions(lesson['id'] as int)) {
        allQuestions.add({...q, '_lessonTitle': lesson['title']});
      }
    }
    // Mezclar y tomar 15 preguntas aleatorias
    allQuestions.shuffle(Random());
    questions = allQuestions.take(15).toList();
    _setupCurrentQuestion();
  }

  void _setupCurrentQuestion() {
    _choice = null;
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
    final isSentence = q['type'] == 'sentence';
    final isCorrect = selectedAnswer == q['correct'];

    return ExerciseExitGuard(
        title: '¿Salir del repaso?',
        message: 'Perderás el avance de este repaso.',
        child: Scaffold(
          backgroundColor: context.scaffoldBg,
          appBar: ExerciseTopBar(
            progress:
                (currentQuestion + (showResult ? 1 : 0)) / questions.length,
            onClose: _showExitDialog,
            trailing: ExerciseCounter(
                icon: Icons.bolt_rounded,
                value: '$score',
                color: const Color(0xFFE8A317)),
          ),
          body: Column(
            children: [
              Expanded(
                child: ResponsiveBody(
                  maxWidth: 600,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ExerciseTag(
                            icon: Icons.replay_rounded,
                            label: 'Repaso · ${lessonInfo['title']}',
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ExerciseHeading(
                          kicker:
                              'Pregunta ${currentQuestion + 1} de ${questions.length}',
                          question: q['question'],
                          image: q['image'],
                        ),
                        const SizedBox(height: 24),
                        if (isSentence)
                          ExerciseSentenceBuilder(
                            selected: selectedWords,
                            available: availableWords,
                            locked: showResult,
                            onAdd: _selectWord,
                            onRemove: _removeWord,
                          )
                        else
                          for (var i = 0; i < q['options'].length; i++)
                            _buildOption(q['options'][i], q['correct'], i + 1),
                      ],
                    ),
                  ),
                ),
              ),
              ExerciseFeedbackPanel(
                showResult: showResult,
                isCorrect: isCorrect,
                correctAnswer: '${q['correct']}',
                canCheck:
                    isSentence ? selectedWords.isNotEmpty : _choice != null,
                onCheck: () => isSentence
                    ? _checkSentenceAnswer()
                    : _checkAnswer(_choice!),
                onContinue: _nextQuestion,
                continueText: currentQuestion < questions.length - 1
                    ? 'Continuar'
                    : 'Finalizar',
              ),
            ],
          ),
        ));
  }

  Map<String, dynamic> _getLessonInfo(Map<String, dynamic> question) =>
      {'title': question['_lessonTitle'] ?? 'Repaso'};

  Widget _buildOption(String text, String correct, int number) {
    final isCorrect = text == correct;
    final state = showResult
        ? (isCorrect
            ? OptionState.correct
            : (selectedAnswer == text ? OptionState.wrong : OptionState.idle))
        : (_choice == text ? OptionState.selected : OptionState.idle);
    return ExerciseOption(
      text: text,
      number: number,
      state: state,
      onTap: showResult ? null : () => setState(() => _choice = text),
    );
  }

  Future<void> _showExitDialog() async {
    if (await confirmExerciseExit(context,
            title: '¿Salir del repaso?',
            message: 'Perderás el avance de este repaso.') &&
        mounted) {
      Navigator.pop(context);
    }
  }

  Widget _buildCompletedScreen() {
    final percentage = (correctAnswers / questions.length * 100).round();
    final isPerfect = correctAnswers == questions.length;
    final blocked = _isSavingProgress || _saveError != null;

    return ExerciseResultView(
      icon: isPerfect ? Icons.emoji_events_rounded : Icons.replay_rounded,
      color: isPerfect ? const Color(0xFFE8A317) : AppColors.primary,
      title: isPerfect ? '¡Repaso perfecto!' : '¡Repaso completado!',
      subtitle: isPerfect
          ? 'Sin errores. Tu quechua está en forma.'
          : 'Sigue practicando para afianzar lo aprendido.',
      stats: [
        ResultStat(
            Icons.bolt_rounded,
            _isSavingProgress ? '...' : '${_xpResult?.grantedXp ?? 0}',
            'XP total',
            const Color(0xFFE8A317)),
        ResultStat(
            Icons.check_circle_rounded,
            '$correctAnswers/${questions.length}',
            'Correctas',
            AppColors.success),
        ResultStat(Icons.track_changes_rounded, '$percentage%', 'Precisión',
            AppColors.primary),
      ],
      extra: [
        PracticeXpCapNotice(result: _xpResult),
        PracticeSaveStatus(
          isSaving: _isSavingProgress,
          errorMessage: _saveError,
          onRetry: _saveProgress,
        ),
      ],
      primaryText: 'Practicar de nuevo',
      onPrimary: blocked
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
      secondaryText: 'Volver al menú',
      onSecondary: blocked ? null : () => Navigator.pop(context),
    );
  }
}
