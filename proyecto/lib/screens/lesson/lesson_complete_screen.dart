import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../widgets/animations.dart';
import '../../services/audio_service.dart';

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
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(),
                    // Icono de celebración
                    FadeSlideAnimation(
                      delay: 0,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          color: widget.isPerfect
                              ? AppColors.warning.withValues(alpha: 0.2)
                              : AppColors.success.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          widget.isPerfect
                              ? Icons.emoji_events_rounded
                              : Icons.check_circle_rounded,
                          size: 80,
                          color: widget.isPerfect
                              ? AppColors.warning
                              : AppColors.success,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Título
                    FadeSlideAnimation(
                      delay: 1,
                      child: Text(
                        widget.isPerfect
                            ? '¡Perfecto!'
                            : '¡Lección Completada!',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: context.textPrimary,
                        ),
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
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(3, (index) {
                              final isEarned = index < _starsEarned;
                              final delay = index * 0.2;
                              final progress =
                                  ((_starAnimation.value - delay) / 0.6)
                                      .clamp(0.0, 1.0);

                              return Transform.scale(
                                scale: isEarned ? progress : 0.8,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  child: Icon(
                                    Icons.star_rounded,
                                    size: index == 1 ? 80 : 60,
                                    color: isEarned
                                        ? AppColors.warning
                                        : (context.isDark
                                            ? Colors.grey.shade600
                                            : Colors.grey.shade300),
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
                      child: Container(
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
                            _StatItem(
                              icon: Icons.bolt_rounded,
                              iconColor: AppColors.warning,
                              value: '+${widget.xpEarned}',
                              label: 'XP',
                            ),
                            Container(
                              width: 1,
                              height: 40,
                              color: context.dividerClr,
                            ),
                            _StatItem(
                              icon: Icons.check_circle_rounded,
                              iconColor: AppColors.success,
                              value:
                                  '${widget.correctAnswers}/${widget.totalQuestions}',
                              label: 'Correctas',
                            ),
                            Container(
                              width: 1,
                              height: 40,
                              color: context.dividerClr,
                            ),
                            _StatItem(
                              icon: Icons.percent_rounded,
                              iconColor: AppColors.primary,
                              value:
                                  '${(widget.correctAnswers / widget.totalQuestions * 100).round()}%',
                              label: 'Precisión',
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(),

                    // Botón continuar
                    FadeSlideAnimation(
                      delay: 5,
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _closeLessonFlow,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.success,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 4,
                            shadowColor:
                                AppColors.success.withValues(alpha: 0.4),
                          ),
                          child: const Text(
                            'Continuar',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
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
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _StatItem({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: context.textPrimary,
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
