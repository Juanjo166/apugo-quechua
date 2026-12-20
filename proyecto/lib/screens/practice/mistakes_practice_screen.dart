import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../data/lesson_data.dart';
import '../../widgets/achievement_unlocked_dialog.dart';
import '../../widgets/exercise_ui.dart';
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

  /// Opción marcada antes de pulsar COMPROBAR.
  String? _choice;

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

  Future<void> _confirmExit() async {
    if (await confirmExerciseExit(context,
            title: '¿Salir del repaso de errores?') &&
        mounted) {
      Navigator.pop(context);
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
      final q = questions[currentQuestion];
      final isSentence = q['type'] == 'sentence';
      content = ExerciseExitGuard(
          title: '¿Salir del repaso de errores?',
          child: Scaffold(
            backgroundColor: context.scaffoldBg,
            appBar: ExerciseTopBar(
              progress:
                  (currentQuestion + (showResult ? 1 : 0)) / questions.length,
              onClose: _confirmExit,
              color: _red,
              trailing: ExerciseCounter(
                icon: Icons.error_rounded,
                value: '${questions.length - correctAnswers}',
                color: _red,
              ),
            ),
            body: Column(
              children: [
                Expanded(
                  child: ResponsiveBody(
                    maxWidth: 600,
                    child: _buildQuestionContent(),
                  ),
                ),
                ExerciseFeedbackPanel(
                  showResult: showResult,
                  isCorrect: selectedAnswer == q['correct'],
                  correctAnswer: '${q['correct']}',
                  canCheck:
                      isSentence ? selectedWords.isNotEmpty : _choice != null,
                  onCheck: () => isSentence
                      ? _checkSentenceAnswer()
                      : _checkAnswer(_choice!),
                  onContinue: _nextQuestion,
                ),
              ],
            ),
          ));
    }

    return content;
  }

  static const _red = Color(0xFFE5484D);

  Widget _buildEmptyState() {
    return ExerciseResultView(
      icon: Icons.verified_rounded,
      color: AppColors.success,
      title: '¡Sin errores pendientes!',
      subtitle: 'Todo lo que fallaste ya está corregido. Sigue así.',
      stats: const [],
      primaryText: 'Volver',
      onPrimary: () => Navigator.pop(context),
    );
  }

  Widget _buildQuestionContent() {
    final q = questions[currentQuestion];
    final type = q['type'] ?? 'choice';
    final times = q['timesWrong'] ?? 1;
    final lesson = q['lessonNumber'];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            ExerciseTag(
              icon: Icons.replay_rounded,
              label: 'Fallada $times ${times == 1 ? 'vez' : 'veces'}',
              color: _red,
            ),
            if (lesson != null)
              ExerciseTag(
                icon: Icons.menu_book_rounded,
                label: 'Lección $lesson · ${LessonData.getLessonTitle(lesson)}',
                color: const Color(0xFFE8892B),
              ),
          ]),
          const SizedBox(height: 16),
          ExerciseHeading(
            kicker: type == 'sentence'
                ? 'Ordena las palabras'
                : 'Elige la respuesta correcta',
            question: q['question'],
            image: q['image'],
          ),
          const SizedBox(height: 24),
          if (type == 'sentence')
            ExerciseSentenceBuilder(
              selected: selectedWords,
              available: availableWords,
              locked: showResult,
              onAdd: _selectWord,
              onRemove: _removeWord,
            )
          else
            _buildChoiceOptions(q),
        ],
      ),
    );
  }

  Widget _buildChoiceOptions(Map<String, dynamic> q) {
    final options = List<String>.from(q['options'] ?? []);
    return Column(
      children: [
        for (var i = 0; i < options.length; i++)
          ExerciseOption(
            text: options[i],
            number: i + 1,
            state: showResult
                ? (options[i] == q['correct']
                    ? OptionState.correct
                    : (selectedAnswer == options[i]
                        ? OptionState.wrong
                        : OptionState.idle))
                : (_choice == options[i]
                    ? OptionState.selected
                    : OptionState.idle),
            onTap:
                showResult ? null : () => setState(() => _choice = options[i]),
          ),
      ],
    );
  }

  Widget _buildCompletionScreen() {
    final accuracy = questions.isNotEmpty
        ? ((correctAnswers / questions.length) * 100).round()
        : 0;
    final remainingErrors = questions.length - correctAnswers;
    final good = accuracy >= 70;

    return ExerciseResultView(
      icon: good ? Icons.track_changes_rounded : Icons.fitness_center_rounded,
      color: good ? AppColors.success : const Color(0xFFE8892B),
      title: good ? '¡Muy bien!' : '¡Sigue practicando!',
      subtitle: 'Repasaste ${questions.length} '
          '${questions.length == 1 ? 'error' : 'errores'}.',
      stats: [
        ResultStat(Icons.check_circle_rounded, '$correctAnswers', 'Corregidos',
            AppColors.success),
        ResultStat(Icons.track_changes_rounded, '$accuracy%', 'Precisión',
            AppColors.primary),
        ResultStat(Icons.error_rounded, '$remainingErrors', 'Pendientes', _red),
      ],
      extra: [
        PracticeXpCapNotice(result: _xpResult),
        PracticeSaveStatus(
          isSaving: _isSavingProgress,
          errorMessage: _saveError,
          onRetry: _saveProgress,
        ),
      ],
      primaryText: 'Continuar',
      onPrimary: _isSavingProgress || _saveError != null
          ? null
          : () => Navigator.pop(context),
    );
  }
}
