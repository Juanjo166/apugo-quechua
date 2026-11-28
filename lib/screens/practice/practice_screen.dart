import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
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
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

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
    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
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

          return CustomScrollView(
            slivers: [
              // Header con gradiente
              SliverToBoxAdapter(
                child: _buildHeader(hearts, streak, totalXP),
              ),

              // Stats rápidos
              SliverToBoxAdapter(
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: SlideTransition(
                    position: _slideAnim,
                    child: _buildQuickStats(hearts, streak, totalXP),
                  ),
                ),
              ),

              // Título modos
              SliverToBoxAdapter(
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Modos de Práctica',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: context.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Cards de práctica
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildAnimatedCard(
                      delay: 0,
                      child: _buildPracticeCardNew(
                        icon: Icons.bolt_rounded,
                        title: 'Contrarreloj',
                        subtitle: '60 segundos de acción',
                        description: 'Responde rápido y gana puntos extra',
                        gradientColors: [
                          const Color(0xFF667eea),
                          const Color(0xFF764ba2),
                        ],
                        iconBg: const Color(0xFF667eea),
                        stats: '⚡ +10 XP por respuesta',
                        onTap: () => _navigateTo(const TimedPracticeScreen()),
                      ),
                    ),
                    _buildAnimatedCard(
                      delay: 100,
                      child: _buildPracticeCardNew(
                        icon: Icons.auto_awesome_rounded,
                        title: 'Repaso General',
                        subtitle: '15 preguntas aleatorias',
                        description: 'Practica todo lo aprendido',
                        gradientColors: [
                          const Color(0xFF11998e),
                          const Color(0xFF38ef7d),
                        ],
                        iconBg: const Color(0xFF11998e),
                        stats: '🎯 De todas las lecciones',
                        onTap: () => _navigateTo(const ReviewPracticeScreen()),
                      ),
                    ),
                    // Nueva tarjeta de Repasar Errores
                    _buildAnimatedCard(
                      delay: 150,
                      child: StreamBuilder<int>(
                        stream: _missedQuestionsStream,
                        builder: (context, snapshot) {
                          final errorCount = snapshot.data ?? 0;
                          return _buildPracticeCardNew(
                            icon: Icons.replay_rounded,
                            title: 'Repasar Errores',
                            subtitle: errorCount > 0
                                ? '$errorCount ${errorCount == 1 ? 'pregunta' : 'preguntas'} pendientes'
                                : 'Sin errores pendientes',
                            description: 'Practica las preguntas que fallaste',
                            gradientColors: errorCount > 0
                                ? [
                                    const Color(0xFFf5576c),
                                    const Color(0xFFf093fb)
                                  ]
                                : [Colors.grey.shade400, Colors.grey.shade500],
                            iconBg: errorCount > 0
                                ? const Color(0xFFf5576c)
                                : Colors.grey.shade400,
                            stats: errorCount > 0
                                ? '🔥 Corrige tus errores'
                                : '✅ ¡Todo bien!',
                            isLocked: errorCount == 0,
                            onTap: errorCount > 0
                                ? () =>
                                    _navigateTo(const MistakesPracticeScreen())
                                : null,
                          );
                        },
                      ),
                    ),
                    _buildAnimatedCard(
                      delay: 200,
                      child: _buildPracticeCardNew(
                        icon: Icons.headphones_rounded,
                        title: 'Escucha',
                        subtitle: 'Entrena tu oído',
                        description: 'Ejercicios de audio en Quechua',
                        gradientColors: [
                          Colors.grey.shade400,
                          Colors.grey.shade500,
                        ],
                        iconBg: Colors.grey.shade400,
                        stats: '🔒 Próximamente',
                        isLocked: true,
                        onTap: null,
                      ),
                    ),
                    _buildAnimatedCard(
                      delay: 300,
                      child: _buildPracticeCardNew(
                        icon: Icons.record_voice_over_rounded,
                        title: 'Pronunciación',
                        subtitle: 'Habla y practica',
                        description: 'Mejora tu pronunciación',
                        gradientColors: [
                          Colors.grey.shade400,
                          Colors.grey.shade500,
                        ],
                        iconBg: Colors.grey.shade400,
                        stats: '🔒 Próximamente',
                        isLocked: true,
                        onTap: null,
                      ),
                    ),
                    const SizedBox(height: 100),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(int hearts, int streak, int totalXP) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF58cc02),
            Color(0xFF46a302),
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Zona de Práctica',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '¡Mantén tu racha activa! 🔥',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.fitness_center_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickStats(int hearts, int streak, int totalXP) {
    return Transform.translate(
      offset: const Offset(0, -1),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: context.isDark ? 0.2 : 0.08,
              ),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildStatItem(
              icon: Icons.favorite_rounded,
              value: '$hearts',
              label: 'Vidas',
              color: Colors.red,
              onTap: hearts < 5 ? () => _showRefillDialog() : null,
            ),
            Container(width: 1, height: 40, color: context.dividerClr),
            _buildStatItem(
              icon: Icons.local_fire_department_rounded,
              value: '$streak',
              label: 'Racha',
              color: Colors.orange,
            ),
            Container(width: 1, height: 40, color: context.dividerClr),
            _buildStatItem(
              icon: Icons.star_rounded,
              value: '$totalXP',
              label: 'XP Total',
              color: Colors.amber,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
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
      ),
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

  Widget _buildPracticeCardNew({
    required IconData icon,
    required String title,
    required String subtitle,
    required String description,
    required List<Color> gradientColors,
    required Color iconBg,
    required String stats,
    bool isLocked = false,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLocked
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  onTap?.call();
                },
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: isLocked
                      ? Colors.grey.withValues(alpha: 0.1)
                      : gradientColors[0].withValues(alpha: 0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                // Icono con gradiente
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isLocked
                          ? [Colors.grey.shade300, Colors.grey.shade400]
                          : gradientColors,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: isLocked
                        ? null
                        : [
                            BoxShadow(
                              color: gradientColors[0].withValues(alpha: 0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  child: Icon(
                    isLocked ? Icons.lock_rounded : icon,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                // Contenido
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isLocked
                              ? Colors.grey.shade500
                              : context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: isLocked
                              ? Colors.grey.shade400
                              : context.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isLocked
                              ? context.subtleBg
                              : gradientColors[0].withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          stats,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isLocked
                                ? Colors.grey.shade500
                                : gradientColors[0],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Flecha
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isLocked
                        ? context.subtleBg
                        : gradientColors[0].withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isLocked
                        ? Icons.lock_outline_rounded
                        : Icons.arrow_forward_ios_rounded,
                    color: isLocked ? Colors.grey.shade400 : gradientColors[0],
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
