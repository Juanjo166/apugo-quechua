import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../widgets/apugo_ui.dart';
import '../../services/firestore_service.dart';
import '../../models/user_progress.dart';
import 'timed_practice_screen.dart';
import 'review_practice_screen.dart';
import 'mistakes_practice_screen.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  late AnimationController _animController;

  // Cache de streams para evitar recrearlos
  late final Stream<UserProgress?> _userProgressStream;
  late final Stream<int> _missedQuestionsStream;
  bool _animationCompleted = false;

  @override
  void initState() {
    super.initState();
    // Cachear streams
    _userProgressStream = _firestoreService.userProgressStream();
    _missedQuestionsStream = _firestoreService.missedQuestionsCountStream();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _animController.forward().then((_) {
      _animationCompleted = true;
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: StreamBuilder<UserProgress?>(
        stream: _userProgressStream,
        builder: (context, snapshot) {
          final progress = snapshot.data;
          final hearts = progress?.hearts ?? 5;
          final streak = progress?.streak ?? 0;
          final totalXP = progress?.totalXp ?? 0;

          final wide = ResponsiveUtils.showRightPanel(context);
          return CustomScrollView(
            slivers: [
              SliverSafeArea(
                bottom: false,
                sliver: SliverPadding(
                  // El fondo suma la altura de la barra de cristal (extendBody).
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    100 + MediaQuery.paddingOf(context).bottom,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      if (!wide) ...[
                        _buildStatsRow(hearts, streak, totalXP),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      _buildAnimatedCard(delay: 0, child: _buildHero()),
                      _sectionTitle('Tu colección'),
                      _buildAnimatedCard(
                        delay: 100,
                        child: _modeCard(
                          icon: Icons.auto_awesome_rounded,
                          color: const Color(0xFF2E9E57),
                          title: 'Repaso general',
                          description:
                              '15 preguntas al azar de todas tus lecciones',
                          onTap: () =>
                              _navigateTo(const ReviewPracticeScreen()),
                        ),
                      ),
                      _buildAnimatedCard(
                        delay: 150,
                        child: StreamBuilder<int>(
                          stream: _missedQuestionsStream,
                          builder: (context, snapshot) {
                            final errorCount = snapshot.data ?? 0;
                            return _modeCard(
                              icon: Icons.replay_rounded,
                              color: const Color(0xFFE8892B),
                              title: 'Errores',
                              description: errorCount > 0
                                  ? 'Haz una lección con las '
                                      '$errorCount ${errorCount == 1 ? 'pregunta' : 'preguntas'} que fallaste'
                                  : 'Sin errores pendientes. ¡Todo bien!',
                              badge: errorCount > 0
                                  ? (errorCount > 30 ? '30+' : '$errorCount')
                                  : null,
                              onTap: errorCount > 0
                                  ? () => _navigateTo(
                                      const MistakesPracticeScreen())
                                  : null,
                            );
                          },
                        ),
                      ),
                      _sectionTitle('Próximamente'),
                      _buildAnimatedCard(
                        delay: 200,
                        child: _modeCard(
                          icon: Icons.headphones_rounded,
                          color: AppColors.primary,
                          title: 'Escucha',
                          description: 'Entrena tu oído con audios en quechua',
                          locked: true,
                        ),
                      ),
                      _buildAnimatedCard(
                        delay: 300,
                        child: _modeCard(
                          icon: Icons.record_voice_over_rounded,
                          color: const Color(0xFFE5484D),
                          title: 'Pronunciación',
                          description: 'Habla y mejora tu pronunciación',
                          locked: true,
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 12),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
      );

  Widget _buildStatsRow(int hearts, int streak, int totalXP) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        ApuStatChip(kind: ApuStatKind.streak, value: '$streak'),
        ApuStatChip(kind: ApuStatKind.xp, value: '$totalXP'),
        GestureDetector(
          onTap: hearts < 5 ? _showRefillDialog : null,
          child: ApuStatChip(kind: ApuStatKind.hearts, value: '$hearts'),
        ),
      ],
    );
  }

  /// Tarjeta destacada (Contrarreloj) con ilustración y botón propio.
  Widget _buildHero() {
    const color = Color(0xFF7A5AC8);
    const deep = Color(0xFF4B2F94);
    return Container(
      height: 210,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, color, deep],
        ),
      ),
      child: Stack(children: [
        Positioned(
          right: -30,
          bottom: -30,
          child: Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.10),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16), width: 18),
            ),
            child: const Icon(Icons.bolt_rounded,
                size: 110, color: Color(0xFFFFD166)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Contrarreloj',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('60 segundos para responder todo lo que puedas',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
              const Spacer(),
              ApuPressable(
                color: Colors.white,
                borderColor: const Color(0xFFD9D2F0),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                onTap: () {
                  HapticFeedback.lightImpact();
                  _navigateTo(const TimedPracticeScreen());
                },
                child: Text('EMPEZAR  +10 XP',
                    style: AppFonts.button.copyWith(color: color)),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  /// Modo de práctica: tarjeta con borde de 2 px e ilustración a la derecha.
  Widget _modeCard({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
    String? badge,
    bool locked = false,
    VoidCallback? onTap,
  }) {
    final text = Theme.of(context).textTheme;
    final tint = locked ? context.textSecondary : color;
    final card = ApuPressable(
      onTap: locked || onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap();
            },
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 104,
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(
            right: -18,
            top: 6,
            bottom: 6,
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tint.withValues(alpha: 0.14),
                ),
                child: Icon(locked ? Icons.lock_rounded : icon,
                    color: tint, size: 46),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 110, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title,
                    style: text.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: locked
                            ? context.textSecondary
                            : context.textPrimary)),
                const SizedBox(height: 4),
                Text(description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium),
              ],
            ),
          ),
        ]),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child:
          Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
        Opacity(opacity: locked ? 0.7 : 1, child: card),
        if (badge != null)
          Positioned(
            right: -6,
            top: -10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFE5484D),
                borderRadius: BorderRadius.circular(AppRadii.full),
                border: Border.all(color: context.scaffoldBg, width: 2),
              ),
              child: Text(badge,
                  style: AppFonts.caps
                      .copyWith(color: Colors.white, fontSize: 12)),
            ),
          ),
      ]),
    );
  }

  Widget _buildAnimatedCard({required int delay, required Widget child}) {
    // Si la animación ya completó, mostrar directamente sin animar
    if (_animationCompleted) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 0),
        child: child,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 400 + delay),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  void _navigateTo(Widget screen) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1, 0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            )),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  void _showRefillDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: context.sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.handleColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: const Text('❤️', style: TextStyle(fontSize: 50)),
            ),
            const SizedBox(height: 20),
            const Text(
              '¿Necesitas más vidas?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Los corazones se regeneran automáticamente\n1 cada 30 minutos',
              style: TextStyle(
                fontSize: 14,
                color: context.textSecondary,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(color: context.borderColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'Esperar',
                      style: TextStyle(
                        color: context.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await _firestoreService.refillHearts();
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.play_circle_filled, size: 20),
                    label: const Text(
                      'Ver anuncio',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
