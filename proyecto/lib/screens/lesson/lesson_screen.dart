import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/lesson_data.dart';
import '../../widgets/button_3d.dart';
import '../../widgets/apugo_ui.dart';
import '../../widgets/exercise_ui.dart';
import '../../widgets/animations.dart';
import '../../services/firestore_service.dart';
import '../../services/course_progress_sync.dart';
import '../../services/audio_service.dart';
import '../../services/pronunciation_service.dart';
import '../../widgets/achievement_unlocked_dialog.dart';
import '../../widgets/audio_button.dart';
import '../../widgets/loading_states.dart';
import 'lesson_complete_screen.dart';

class LessonScreen extends StatefulWidget {
  final int lessonNumber;
  final Color color;

  const LessonScreen({
    super.key,
    required this.lessonNumber,
    this.color = AppColors.primary,
  });

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen>
    with SingleTickerProviderStateMixin {
  int currentQuestion = 0;
  int score = 0;
  int hearts = 5; // Corazones locales
  String? selectedAnswer;
  bool showResult = false;
  bool _shakeWrong = false;
  bool _isLoadingHearts = true;
  bool _isCompletingLesson = false;
  List<String> selectedWords = [];
  late List<Map<String, dynamic>> questions;
  final FirestoreService _firestoreService = FirestoreService();
  final CourseProgressSync _courseSync = CourseProgressSync();

  /// Intento abierto en el backend desplegado (null sin backend o si falló).
  Future<String?>? _serverAttempt;
  final AudioService _audioService = AudioService();
  late AnimationController _progressController;
  late Animation<double> _progressAnimation;

  // Sistema de repetición de preguntas fallidas
  int _originalQuestionsCount = 0;
  int _correctAnswersCount = 0;
  bool _isRetryQuestion = false;

  /// Se marca al primer fallo y ya no se limpia: acertar el reintento no
  /// convierte la lección en perfecta.
  bool _hasMistake = false;

  /// Aciertos a la primera. Es la cifra real de precisión: _correctAnswersCount
  /// incluye los reintentos, así que al terminar siempre vale el total.
  int _firstTryCorrectCount = 0;

  @override
  void initState() {
    super.initState();
    questions = LessonData.getQuestions(widget.lessonNumber);
    _originalQuestionsCount = questions.length;
    if (_courseSync.isEnabled &&
        LessonData.isCourseLessonNumber(widget.lessonNumber)) {
      _serverAttempt = _courseSync.startLesson(widget.lessonNumber);
    }
    _loadHearts();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    // Iniciar la barra en 0
    _progressAnimation = const AlwaysStoppedAnimation(0.0);
  }

  Future<void> _loadHearts() async {
    // Verificar y regenerar corazones basado en tiempo
    final regeneratedHearts =
        await _firestoreService.checkAndRegenerateHearts();
    if (mounted) {
      setState(() {
        hearts = regeneratedHearts;
        _isLoadingHearts = false;
      });
      // Ya no bloqueamos aquí - la verificación se hace antes de iniciar la lección
    }
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  void checkAnswer(String answer) {
    if (showResult) return;

    HapticFeedback.mediumImpact();
    final isCorrect = answer == questions[currentQuestion]['correct'];

    // Reproducir sonido correspondiente
    if (isCorrect) {
      _audioService.playCorrect();
    } else {
      _audioService.playWrong();
    }

    setState(() {
      selectedAnswer = answer;
      showResult = true;
      _shakeWrong = !isCorrect;
      if (isCorrect) {
        // Solo suma puntos completos si no es pregunta de reintento
        score += _isRetryQuestion ? 10 : 20;
        _correctAnswersCount++;
        if (!_isRetryQuestion) {
          _firstTryCorrectCount++;
        }
        _isRetryQuestion = false;
      } else {
        // Perder un corazón y guardar el error
        _hasMistake = true;
        _loseHeart();
        // Solo guardar en errores si es la primera vez que falla esta pregunta
        if (!_isRetryQuestion) {
          _saveMissedQuestion();
        }
        // Añadir la pregunta al final para repetirla
        _addQuestionToRetry();
      }
    });

    // Reset shake después de la animación
    if (!isCorrect) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) setState(() => _shakeWrong = false);
      });
    }
  }

  void _addQuestionToRetry() {
    // Clonar la pregunta actual y añadirla al final
    final questionToRetry =
        Map<String, dynamic>.from(questions[currentQuestion]);
    questions.add(questionToRetry);
  }

  Future<void> _saveMissedQuestion() async {
    await _firestoreService.saveMissedQuestion(
      lessonNumber: widget.lessonNumber,
      question: questions[currentQuestion],
    );
  }

  Future<void> _loseHeart() async {
    if (hearts > 0) {
      setState(() => hearts--);
      await _firestoreService.useHeart();
      _audioService.playLoseHeart();
      // Los corazones pueden llegar a 0, pero el usuario puede terminar la lección
    }
  }

  /// Detecta si la pregunta contiene texto en Quechua entre comillas
  bool _hasQuechuaInQuestion(String question) {
    // Buscar texto entre comillas (usualmente es Quechua)
    return question.contains('"') || question.contains('Traduce');
  }

  /// Extrae el texto en Quechua de la pregunta
  String _extractQuechuaFromQuestion(String question) {
    // Extraer texto entre comillas
    final regex = RegExp(r'"([^"]+)"');
    final match = regex.firstMatch(question);
    if (match != null) {
      return match.group(1) ?? '';
    }
    return question;
  }

  void nextQuestion() {
    if (_isCompletingLesson) return;

    if (currentQuestion < questions.length - 1) {
      // Verificar si la siguiente pregunta es un reintento
      final nextIndex = currentQuestion + 1;
      _isRetryQuestion = nextIndex >= _originalQuestionsCount;

      setState(() {
        currentQuestion++;
        selectedAnswer = null;
        showResult = false;
        selectedWords = [];
      });

      // Calcular nuevo progreso basado en respuestas correctas
      final newProgress =
          (_correctAnswersCount / _originalQuestionsCount).clamp(0.0, 1.0);

      // Solo animar si el nuevo progreso es mayor (nunca retroceder)
      if (newProgress > _progressAnimation.value) {
        _progressAnimation = Tween<double>(
          begin: _progressAnimation.value,
          end: newProgress,
        ).animate(CurvedAnimation(
          parent: _progressController,
          curve: Curves.easeOut,
        ));
        _progressController.forward(from: 0);
      }
    } else {
      setState(() => _isCompletingLesson = true);
      // Animar la barra al 100% antes de completar
      _progressAnimation = Tween<double>(
        begin: _progressAnimation.value,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: _progressController,
        curve: Curves.easeOut,
      ));
      _progressController.forward(from: 0).then((_) {
        // Guardar progreso en Firestore al completar la lección
        _saveLessonProgress();
      });
    }
  }

  Future<void> _saveLessonProgress() async {
    // Perfecta = sin ningún fallo. No sirve comparar aciertos contra el total:
    // las preguntas falladas se reencolan y al acertar el reintento el contador
    // llegaba igualmente al total.
    final isPerfect = !_hasMistake;

    late int xpEarned;
    try {
      // El servicio devuelve el XP realmente concedido, que puede estar
      // reducido si esta lección ya se había completado.
      xpEarned = await _firestoreService.completeLession(
        lessonNumber: widget.lessonNumber,
        score: score,
        totalQuestions: _originalQuestionsCount,
        isPerfect: isPerfect,
      );
    } catch (e) {
      debugPrint('Error guardando progreso: $e');
      if (!mounted) return;
      setState(() => _isCompletingLesson = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'No pudimos guardar la lección. Revisa tu conexión e inténtalo de nuevo.',
          ),
          action: SnackBarAction(
            label: 'REINTENTAR',
            onPressed: () {
              if (_isCompletingLesson) return;
              setState(() => _isCompletingLesson = true);
              _saveLessonProgress();
            },
          ),
        ),
      );
      return;
    }

    // El XP de lecciones y el ranking viven en PostgreSQL (SDD-009). Si el
    // servidor no confirma, se avisa sin bloquear: la lección ya quedó en
    // Firestore y reintentar con el mismo intento no duplica XP.
    if (_courseSync.isEnabled &&
        LessonData.isCourseLessonNumber(widget.lessonNumber)) {
      try {
        final receipt = await _courseSync.completeLesson(
            _serverAttempt, widget.lessonNumber, _firstTryCorrectCount);
        if (receipt != null) xpEarned = receipt.xpEarned;
      } catch (e) {
        debugPrint('No se registró la lección en el servidor: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Tu lección se guardó, pero el ranking no se actualizó. Revisa tu conexión.'),
          ));
        }
      }
    }

    try {
      final newAchievements =
          await _firestoreService.checkAndUnlockAchievements();
      if (newAchievements.isNotEmpty && mounted) {
        await AchievementUnlockedDialog.showMultiple(context, newAchievements);
      }
    } catch (e) {
      // La lección ya quedó guardada; un fallo secundario de logros no debe
      // provocar otro cobro de XP al reintentar.
      debugPrint('Error comprobando logros: $e');
    }

    if (mounted) {
      // Navegar a la pantalla de celebración
      final lessonData = LessonData.lessons.firstWhere(
        (l) => l['id'] == widget.lessonNumber,
        orElse: () => {'title': 'Lección ${widget.lessonNumber}'},
      );

      await Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              LessonCompleteScreen(
            xpEarned: xpEarned,
            correctAnswers: _firstTryCorrectCount,
            totalQuestions: _originalQuestionsCount,
            isPerfect: isPerfect,
            lessonTitle: lessonData['title'] ?? 'Lección',
          ),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.1),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOut,
                )),
                child: child,
              ),
            );
          },
          transitionDuration: const Duration(milliseconds: 400),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (questions.isEmpty) {
      return Scaffold(
          backgroundColor: context.scaffoldBg,
          body: const Center(child: LoadingMascot()));
    }
    final q = questions[currentQuestion];

    return ExerciseExitGuard(
        enabled: !_isCompletingLesson,
        title: '¿Salir de la lección?',
        message: 'Perderás el avance de esta lección.',
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: Icon(Icons.close, color: context.iconDefault),
              onPressed: () => Navigator.maybePop(context),
            ),
            backgroundColor: context.scaffoldBg,
            elevation: 0,
            titleSpacing: 0,
            title: AnimatedBuilder(
              animation: _progressAnimation,
              builder: (context, child) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: _LessonProgressBar(
                      value: _progressAnimation.value.clamp(0.0, 1.0)),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      hearts > 0 ? Icons.favorite_rounded : Icons.heart_broken,
                      color: hearts > 0
                          ? const Color(0xFFE5484D)
                          : context.textSecondary,
                      size: 28,
                    ),
                    const SizedBox(width: 6),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                      child: Text(
                        _isLoadingHearts ? '...' : '$hearts',
                        key: ValueKey<int>(hearts),
                        style: AppFonts.button.copyWith(
                          fontSize: 18,
                          letterSpacing: 0,
                          color: hearts > 0
                              ? const Color(0xFFE5484D)
                              : context.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ResponsiveBody(
                  maxWidth: 600,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        Text(
                          _exerciseLabel(q).toUpperCase(),
                          semanticsLabel: _exerciseLabel(q),
                          style: AppFonts.caps.copyWith(
                            color: context.primaryAction,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                q['question'],
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (_hasQuechuaInQuestion(q['question']))
                              AudioButton(
                                text:
                                    _extractQuechuaFromQuestion(q['question']),
                                size: 28,
                                color: widget.color,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if ((q['image'] ?? '').toString().isNotEmpty)
                          Center(
                            child: Container(
                              width: 148,
                              height: 148,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: context.subtleBg,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.xl),
                                border: Border(
                                  top: BorderSide(
                                      color: context.borderColor, width: 2),
                                  left: BorderSide(
                                      color: context.borderColor, width: 2),
                                  right: BorderSide(
                                      color: context.borderColor, width: 2),
                                  bottom: BorderSide(
                                      color: context.borderColor, width: 5),
                                ),
                              ),
                              child: Text(
                                q['image'],
                                style: const TextStyle(fontSize: 84),
                              ),
                            ),
                          ),
                        const SizedBox(height: AppSpacing.xl),
                        if (q['type'] == 'sentence')
                          _buildSentence(q)
                        else
                          for (final (i, opt) in (q['options'] as List).indexed)
                            _buildOption(opt, q['correct'], i + 1),
                      ],
                    ),
                  ),
                ),
              ),
              _buildBottomPanel(q),
            ],
          ),
        ));
  }

  Widget _buildOption(String text, String correct, int number) {
    final isSelected = selectedAnswer == text;
    final isCorrect = text == correct;

    Color? fill;
    Color borderColor = context.borderColor;
    Color textColor = context.textPrimary;

    if (showResult && isCorrect) {
      fill = context.isDark
          ? AppColors.success.withValues(alpha: 0.18)
          : AppColors.successLight;
      borderColor = AppColors.success;
      textColor = context.isDark ? const Color(0xFF86EFAC) : AppColors.success;
    } else if (showResult && isSelected && !isCorrect) {
      fill = context.isDark
          ? AppColors.error.withValues(alpha: 0.18)
          : AppColors.errorLight;
      borderColor = AppColors.error;
      textColor = context.isDark ? const Color(0xFFFFB4AB) : AppColors.error;
    } else if (isSelected) {
      fill = context.selectedBg;
      borderColor = context.isDark ? AppColors.darkPrimary : AppColors.brand;
      textColor = context.primaryAction;
    }

    Widget optionContent = ApuPressable(
      color: fill,
      borderColor: borderColor,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: showResult
          ? null
          : () {
              HapticFeedback.selectionClick();
              setState(() => selectedAnswer = text);
            },
      child: Row(
        children: [
          // Tecla numerada, como en los ejercicios de los cursos gamificados.
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor, width: 2),
            ),
            child: ExcludeSemantics(
                child: Text('$number',
                    style: AppFonts.caps.copyWith(
                        color: isSelected || (showResult && isCorrect)
                            ? textColor
                            : context.textSecondary))),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: textColor, fontWeight: FontWeight.w700),
            ),
          ),
          if (showResult && isCorrect)
            const Icon(Icons.check_circle_rounded, color: AppColors.success)
          else if (showResult && isSelected && !isCorrect)
            const Icon(Icons.cancel_rounded, color: AppColors.error)
          else
            IconButton(
              tooltip: 'Escuchar',
              visualDensity: VisualDensity.compact,
              onPressed: () => PronunciationService().speak(text),
              icon: Icon(Icons.volume_up_rounded,
                  color: context.primaryAction, size: 22),
            ),
        ],
      ),
    );

    // Aplicar shake si es incorrecta
    if (showResult && isSelected && !isCorrect) {
      optionContent = ShakeAnimation(
        shake: _shakeWrong,
        child: optionContent,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(selected: isSelected, child: optionContent),
    );
  }

  Widget _wordChip(String word, {required bool chosen, VoidCallback? onTap}) {
    return ApuPressable(
      onTap: onTap,
      radius: AppRadii.base,
      depth: 3,
      color: chosen ? context.selectedBg : null,
      borderColor: chosen
          ? (context.isDark ? AppColors.darkPrimary : AppColors.brand)
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Text(
        word,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: chosen ? context.primaryAction : context.textPrimary),
      ),
    );
  }

  Widget _buildSentence(Map q) {
    List<String> pool = LessonData.getSentenceWords(
      Map<String, dynamic>.from(q),
    )..removeWhere((w) => selectedWords.contains(w));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Zona de respuesta: fichas elegidas sobre una superficie tonal.
        Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: context.borderColor, width: 2),
              bottom: BorderSide(color: context.borderColor, width: 2),
            ),
          ),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: selectedWords
                .map((w) => _wordChip(
                      w,
                      chosen: true,
                      onTap: showResult
                          ? null
                          : () => setState(() => selectedWords.remove(w)),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: pool
              .map((w) => _wordChip(
                    w,
                    chosen: false,
                    onTap: showResult
                        ? null
                        : () => setState(() => selectedWords.add(w)),
                  ))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildBottomPanel(Map q) {
    final isCorrect = selectedAnswer == q['correct'] ||
        (q['type'] == 'sentence' && selectedWords.join(' ') == q['correct']);
    final tone = isCorrect ? AppColors.success : AppColors.error;
    final toneText = context.isDark
        ? (isCorrect ? const Color(0xFF86EFAC) : const Color(0xFFFFB4AB))
        : tone;
    final hasAnswer = q['type'] == 'sentence'
        ? selectedWords.isNotEmpty
        : selectedAnswer != null;

    final button = Button3D(
      text: showResult ? 'Continuar' : 'Comprobar',
      color: showResult ? tone : AppColors.primary,
      isLoading: _isCompletingLesson,
      onPressed: _isCompletingLesson || (!showResult && !hasAnswer)
          ? null
          : () {
              if (!showResult) {
                if (q['type'] == 'sentence') {
                  checkAnswer(selectedWords.join(' '));
                } else {
                  checkAnswer(selectedAnswer!);
                }
              } else {
                nextQuestion();
              }
            },
    );

    final feedback = Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: context.isDark ? context.cardColor : Colors.white,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isCorrect ? Icons.check_rounded : Icons.close_rounded,
            color: tone,
            size: 42,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isCorrect ? '¡Excelente!' : 'Solución correcta:',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(color: toneText, fontWeight: FontWeight.w700),
              ),
              if (!isCorrect)
                Text(
                  '${q['correct']}',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: toneText),
                ),
            ],
          ),
        ),
      ],
    );

    return AnimatedContainer(
      duration: AppMotion.surfaceEnter,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.lg),
      decoration: BoxDecoration(
        color: showResult
            ? (context.isDark
                ? tone.withValues(alpha: 0.16)
                : (isCorrect ? AppColors.successLight : AppColors.errorLight))
            : context.scaffoldBg,
        border: Border(
          top: BorderSide(
              color: showResult ? Colors.transparent : context.dividerClr,
              width: 2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showResult) ...[feedback, const SizedBox(height: 16)],
                SizedBox(width: double.infinity, child: button),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Etiqueta corta sobre el enunciado, según el tipo de ejercicio.
  String _exerciseLabel(Map q) {
    final kind = switch (q['type']) {
      'sentence' => 'Ordena la frase',
      'fill' => 'Completa la frase',
      'match' => 'Elige la traducción',
      _ => 'Elige la respuesta correcta',
    };
    return 'Ejercicio ${currentQuestion + 1} de ${questions.length} · $kind';
  }
}

/// Barra de avance gruesa con un reflejo claro sobre el relleno.
class _LessonProgressBar extends StatelessWidget {
  const _LessonProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 16,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth * value;
        return Stack(children: [
          Container(
            decoration: BoxDecoration(
              color: context.isDark
                  ? AppColors.darkSurfaceHighest
                  : AppColors.lightSurfaceHighest,
              borderRadius: BorderRadius.circular(AppRadii.full),
            ),
          ),
          if (w > 0)
            Container(
              width: w.clamp(16.0, c.maxWidth),
              decoration: BoxDecoration(
                color: AppColors.brand,
                borderRadius: BorderRadius.circular(AppRadii.full),
              ),
              padding: const EdgeInsets.fromLTRB(8, 3, 8, 0),
              alignment: Alignment.topCenter,
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
              ),
            ),
        ]);
      }),
    );
  }
}
