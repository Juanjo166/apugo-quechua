import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/lesson_data.dart';
import '../../widgets/button_3d.dart';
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

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.close, color: context.iconDefault),
          onPressed: () => Navigator.pop(context),
        ),
        backgroundColor: context.surfaceColor,
        elevation: 0,
        title: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.full),
          child: AnimatedBuilder(
            animation: _progressAnimation,
            builder: (context, child) {
              return LinearProgressIndicator(
                value: _progressAnimation.value,
                minHeight: 12,
                color: AppColors.brand,
                backgroundColor: context.isDark
                    ? AppColors.darkSurfaceHighest
                    : AppColors.lightSurfaceHighest,
              );
            },
          ),
        ),
        actions: [
          // Display de corazones
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: hearts > 0
                  ? (context.isDark
                      ? AppColors.error.withValues(alpha: 0.18)
                      : AppColors.errorContainer)
                  : context.subtleBg,
              borderRadius: BorderRadius.circular(AppRadii.full),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hearts > 0 ? Icons.favorite : Icons.favorite_border,
                  color: hearts > 0 ? AppColors.error : context.textSecondary,
                  size: 20,
                ),
                const SizedBox(width: 4),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) {
                    return ScaleTransition(scale: animation, child: child);
                  },
                  child: Text(
                    _isLoadingHearts ? '...' : '$hearts',
                    key: ValueKey<int>(hearts),
                    style: AppFonts.monoMd.copyWith(
                      color:
                          hearts > 0 ? AppColors.error : context.textSecondary,
                    ),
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
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Text(
                      _exerciseLabel(q),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: context.primaryAction,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            q['question'],
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                        if (_hasQuechuaInQuestion(q['question']))
                          AudioButton(
                            text: _extractQuechuaFromQuestion(q['question']),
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
                            borderRadius: BorderRadius.circular(AppRadii.xl),
                            border: Border.all(color: context.borderColor),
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
                      ...q['options']
                          .map((opt) => _buildOption(opt, q['correct']))
                          .toList(),
                  ],
                ),
              ),
            ),
            _buildBottomPanel(q),
          ],
        ),
      ),
    );
  }

  Widget _buildOption(String text, String correct) {
    bool isSelected = selectedAnswer == text;
    bool isCorrect = text == correct;

    Color baseColor = context.cardColor;
    Color borderColor = context.borderColor;
    Color textColor = context.textPrimary;

    if (showResult && isCorrect) {
      baseColor = context.isDark
          ? AppColors.success.withValues(alpha: 0.15)
          : AppColors.successLight;
      borderColor = AppColors.success;
      textColor = context.isDark ? Colors.white : AppColors.success;
    } else if (showResult && isSelected && !isCorrect) {
      baseColor = context.isDark
          ? AppColors.error.withValues(alpha: 0.15)
          : AppColors.errorLight;
      borderColor = AppColors.error;
      textColor = context.isDark ? Colors.white : AppColors.error;
    } else if (isSelected) {
      baseColor = context.selectedBg;
      borderColor = AppColors.brand;
      textColor = context.primaryAction;
    }

    Widget optionContent = AnimatedContainer(
      duration: AppMotion.stateChange,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: context.isDark
                ? borderColor.withValues(alpha: 0.4)
                : borderColor,
            offset: const Offset(0, 2),
            blurRadius: 0,
          )
        ],
      ),
      child: Row(
        children: [
          // Botón de audio para la opción
          GestureDetector(
            onTap: () {
              PronunciationService().speak(text);
            },
            child: Container(
              padding: const EdgeInsets.all(6),
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: context.selectedBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.volume_up_rounded,
                color: context.primaryAction,
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: textColor),
            ),
          ),
          if (showResult && isCorrect)
            const Icon(Icons.check_circle, color: AppColors.success),
          if (showResult && isSelected && !isCorrect)
            const Icon(Icons.cancel, color: AppColors.error),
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
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: showResult
            ? null
            : () {
                HapticFeedback.selectionClick();
                setState(() => selectedAnswer = text);
              },
        child: optionContent,
      ),
    );
  }

  Widget _wordChip(String word, {required bool chosen, VoidCallback? onTap}) {
    return Material(
      color: chosen ? context.selectedBg : context.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.base),
        side: BorderSide(color: chosen ? AppColors.brand : context.borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.base),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            word,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: chosen ? context.primaryAction : context.textPrimary),
          ),
        ),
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
            color: context.subtleBg,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: context.borderColor),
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
    bool isCorrect = selectedAnswer == q['correct'] ||
        (q['type'] == 'sentence' && selectedWords.join(' ') == q['correct']);

    return Container(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
      decoration: BoxDecoration(
        color: showResult
            ? (isCorrect
                ? (context.isDark
                    ? AppColors.success.withValues(alpha: 0.15)
                    : AppColors.successLight)
                : (context.isDark
                    ? AppColors.error.withValues(alpha: 0.15)
                    : AppColors.errorLight))
            : context.surfaceColor,
        border: Border(
          top: BorderSide(color: context.dividerClr),
        ),
      ),
      child: Column(
        children: [
          if (showResult)
            Row(
              children: [
                Icon(
                  isCorrect ? Icons.check_circle : Icons.cancel,
                  color: isCorrect ? AppColors.success : AppColors.error,
                  size: 40,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCorrect ? '¡Excelente!' : 'Incorrecto',
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  color: isCorrect
                                      ? AppColors.success
                                      : AppColors.error,
                                ),
                      ),
                      if (!isCorrect)
                        Text(
                          'Respuesta: ${q['correct']}',
                          style: const TextStyle(color: AppColors.error),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: Button3D(
              text: showResult ? 'Continuar' : 'Comprobar',
              color: showResult
                  ? (isCorrect ? AppColors.success : AppColors.error)
                  : AppColors.primary,
              isLoading: _isCompletingLesson,
              onPressed: _isCompletingLesson
                  ? null
                  : () {
                      if (!showResult) {
                        if (q['type'] == 'sentence') {
                          if (selectedWords.isNotEmpty) {
                            checkAnswer(selectedWords.join(' '));
                          }
                        } else if (selectedAnswer != null) {
                          checkAnswer(selectedAnswer!);
                        }
                      } else {
                        nextQuestion();
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }

  /// Etiqueta corta sobre el enunciado, según el tipo de ejercicio.
  String _exerciseLabel(Map q) {
    final kind = switch (q['type']) {
      'sentence' => 'Ordena la frase',
      'fill' => 'Completa la frase',
      'match' => 'Une las parejas',
      _ => 'Elige la respuesta correcta',
    };
    return 'Ejercicio ${currentQuestion + 1} de ${questions.length} · $kind';
  }
}
