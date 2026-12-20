import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../widgets/animations.dart';
import '../../services/audio_service.dart';
import '../../widgets/button_3d.dart';
import '../../widgets/exercise_ui.dart';

class LessonCompleteScreen extends StatefulWidget {
  final int xpEarned;
  final int correctAnswers;
  final int totalQuestions;
  final bool isPerfect;
  final String lessonTitle;

  const LessonCompleteScreen({
    super.key,
    required this.xpEarned,
    required this.correctAnswers,
    required this.totalQuestions,
    this.isPerfect = false,
    required this.lessonTitle,
  });

  @override
  State<LessonCompleteScreen> createState() => _LessonCompleteScreenState();
}

class _LessonCompleteScreenState extends State<LessonCompleteScreen>
    with TickerProviderStateMixin {
  bool _showConfetti = false;
  late AnimationController _starController;
  late Animation<double> _starAnimation;
  final AudioService _audioService = AudioService();

  void _closeLessonFlow() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void initState() {
    super.initState();
    _starController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _starAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _starController, curve: Curves.elasticOut),
    );

    // Iniciar animaciones con delay
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() => _showConfetti = true);
        _starController.forward();
        // Reproducir sonido de lección completada
        _audioService.playLessonComplete();
      }
    });
  }

  @override
  void dispose() {
    _starController.dispose();
    super.dispose();
  }

  static const _gold = Color(0xFFE8A317);

  String get _summary {
    final pct = widget.totalQuestions == 0
        ? 0
        : (widget.correctAnswers / widget.totalQuestions * 100).round();
    final title =
        widget.isPerfect ? '¡Lección perfecta!' : '¡Lección completada!';
    return '$title ${widget.lessonTitle}. +${widget.xpEarned} XP, '
        '${widget.correctAnswers}/${widget.totalQuestions} correctas, '
        '$pct% de precisión.';
  }

  Color get _accent => widget.isPerfect ? _gold : AppColors.success;

  int get _starsEarned {
    final percentage = widget.correctAnswers / widget.totalQuestions;
    if (percentage == 1) return 3;
    if (percentage >= 0.8) return 2;
    if (percentage >= 0.6) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return ConfettiWidget(
      isPlaying: _showConfetti && widget.isPerfect,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && mounted) {
            _closeLessonFlow();
          }
        },
        child: Scaffold(
          backgroundColor: context.scaffoldBg,
          body: SafeArea(
            child: ResponsiveBody(
              maxWidth: 600,
              // Se desplaza en teléfonos bajos o con letra grande.
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Spacer(),
                            // Un solo resumen para lectores de pantalla en vez
                            // de leer medalla, estrellas y tarjetas por separado.
                            Semantics(
                              container: true,
                              excludeSemantics: true,
                              label: _summary,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Icono de celebración
                                  FadeSlideAnimation(
                                    delay: 0,
                                    child: Container(
                                      width: 128,
                                      height: 128,
                                      margin: const EdgeInsets.only(bottom: 8),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color.lerp(
                                                _accent, Colors.white, 0.25)!,
                                            _accent,
                                          ],
                                        ),
                                        border: Border.all(
                                            color: Colors.white, width: 5),
                                        boxShadow: [
                                          BoxShadow(
                                              color: AppColors.depth(_accent),
                                              offset: const Offset(0, 8)),
                                        ],
                                      ),
                                      child: Icon(
                                        widget.isPerfect
                                            ? Icons.emoji_events_rounded
                                            : Icons.check_rounded,
                                        size: 72,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 32),

                                  // Título
                                  FadeSlideAnimation(
                                    delay: 1,
                                    child: Text(
                                      widget.isPerfect
                                          ? '¡Lección perfecta!'
                                          : '¡Lección completada!',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: context.isDark
                                                  ? Color.lerp(_accent,
                                                      Colors.white, 0.3)
                                                  : AppColors.depth(_accent)),
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                                  FadeSlideAnimation(
                                    delay: 2,
                                    child: Text(
                                      widget.lessonTitle,
                                      style: TextStyle(
                                        fontSize: 18,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 40),

                                  // Estrellas
                                  FadeSlideAnimation(
                                    delay: 3,
                                    child: AnimatedBuilder(
                                      animation: _starAnimation,
                                      builder: (context, child) {
                                        return Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: List.generate(3, (index) {
                                            final isEarned =
                                                index < _starsEarned;
                                            final delay = index * 0.2;
                                            final progress =
                                                ((_starAnimation.value -
                                                            delay) /
                                                        0.6)
                                                    .clamp(0.0, 1.0);

                                            return Transform.scale(
                                              scale: isEarned ? progress : 0.8,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8),
                                                child: Icon(
                                                  Icons.star_rounded,
                                                  size: index == 1 ? 80 : 60,
                                                  color: isEarned
                                                      ? _gold
                                                      : (context.isDark
                                                          ? AppColors
                                                              .darkSurfaceHighest
                                                          : AppColors
                                                              .lightSurfaceHighest),
                                                ),
                                              ),
                                            );
                                          }),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 40),

                                  // Stats
                                  FadeSlideAnimation(
                                    delay: 4,
                                    child: Row(children: [
                                      Expanded(
                                        child: ResultStatCard(
                                            stat: ResultStat(
                                                Icons.bolt_rounded,
                                                '+${widget.xpEarned}',
                                                'XP total',
                                                _gold)),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: ResultStatCard(
                                            stat: ResultStat(
                                                Icons.check_circle_rounded,
                                                '${widget.correctAnswers}/${widget.totalQuestions}',
                                                'Correctas',
                                                AppColors.success)),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: ResultStatCard(
                                            stat: ResultStat(
                                                Icons.track_changes_rounded,
                                                '${(widget.correctAnswers / widget.totalQuestions * 100).round()}%',
                                                'Precisión',
                                                AppColors.primary)),
                                      ),
                                    ]),
                                  ),
                                ],
                              ),
                            ),

                            const Spacer(),

                            // Botón continuar
                            FadeSlideAnimation(
                              delay: 5,
                              child: SizedBox(
                                width: double.infinity,
                                child: Button3D(
                                  text: 'Continuar',
                                  color: AppColors.success,
                                  onPressed: _closeLessonFlow,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
