import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/lesson_data.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../widgets/achievement_unlocked_dialog.dart';
import '../../widgets/practice_xp_notice.dart';
import '../../widgets/exercise_ui.dart';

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

  Future<void> _confirmExit() async {
    if (await confirmExerciseExit(context, title: '¿Salir del contrarreloj?') &&
        mounted) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timerAnimationController.dispose();
    super.dispose();
  }

  static const _violet = Color(0xFF7A5AC8);
  static const _gold = Color(0xFFE8A317);

  @override
  Widget build(BuildContext context) {
    if (gameOver) {
      return _buildGameOverScreen();
    }

    final q = questions[currentQuestion];
    final isSentence = q['type'] == 'sentence';
    final urgent = timeLeft <= 10;
    final timerColor = urgent ? AppColors.error : _violet;

    return ExerciseExitGuard(
        title: '¿Salir del contrarreloj?',
        child: Scaffold(
          backgroundColor: context.scaffoldBg,
          appBar: ExerciseTopBar(
            progress: timeLeft / 60,
            color: timerColor,
            onClose: _confirmExit,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              ExerciseCounter(
                  icon: Icons.timer_rounded,
                  value: '${timeLeft}s',
                  color: timerColor),
              const SizedBox(width: 14),
              ExerciseCounter(
                  icon: Icons.bolt_rounded, value: '$score', color: _gold),
            ]),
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
                            icon: Icons.bolt_rounded,
                            label: 'Contrarreloj · $correctAnswers correctas',
                            color: _violet,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ExerciseHeading(
                          kicker: isSentence
                              ? 'Ordena la frase'
                              : 'Toca la respuesta correcta',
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
              // En contrarreloj las opciones se califican al tocarlas; solo las
              // frases necesitan COMPROBAR.
              if (isSentence)
                ExerciseFeedbackPanel(
                  showResult: showResult,
                  isCorrect: selectedAnswer == q['correct'],
                  correctAnswer: '${q['correct']}',
                  canCheck: selectedWords.isNotEmpty,
                  onCheck: _checkSentenceAnswer,
                  onContinue: () {},
                  checkColor: _violet,
                ),
            ],
          ),
        ));
  }

  Widget _buildOption(String text, String correct, int number) {
    final state = !showResult
        ? OptionState.idle
        : (text == correct
            ? OptionState.correct
            : (selectedAnswer == text ? OptionState.wrong : OptionState.idle));
    return ExerciseOption(
      text: text,
      number: number,
      state: state,
      onTap: showResult ? null : () => _checkAnswer(text),
    );
  }

  Widget _buildGameOverScreen() {
    final blocked = _isSavingProgress || _saveError != null;
    return ExerciseResultView(
      icon: completedAllQuestions
          ? Icons.emoji_events_rounded
          : Icons.timer_off_rounded,
      color: completedAllQuestions ? AppColors.success : _violet,
      title:
          completedAllQuestions ? '¡Práctica completada!' : '¡Tiempo agotado!',
      subtitle: completedAllQuestions
          ? 'Respondiste todo antes de que acabara el reloj.'
          : 'Respondiste $correctAnswers bien en 60 segundos.',
      stats: [
        ResultStat(
            Icons.bolt_rounded,
            _isSavingProgress ? '...' : '${_xpResult?.grantedXp ?? 0}',
            'XP total',
            _gold),
        ResultStat(Icons.check_circle_rounded, '$correctAnswers', 'Correctas',
            AppColors.success),
        ResultStat(Icons.timer_rounded, '${60 - timeLeft.clamp(0, 60)}s',
            'Tiempo', _violet),
      ],
      extra: [
        PracticeXpCapNotice(result: _xpResult),
        PracticeSaveStatus(
          isSaving: _isSavingProgress,
          errorMessage: _saveError,
          onRetry: _saveProgress,
        ),
      ],
      primaryText: 'Jugar de nuevo',
      onPrimary: blocked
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
      secondaryText: 'Volver al menú',
      onSecondary: blocked ? null : () => Navigator.pop(context),
    );
  }
}
