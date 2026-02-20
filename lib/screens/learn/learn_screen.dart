import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/firestore_service.dart';
import '../../models/user_progress.dart';
import '../lesson/lesson_screen.dart';
import '../dialogue/dialogues_list_screen.dart';

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: StreamBuilder<UserProgress?>(
        stream: _firestoreService.userProgressStream(),
        builder: (context, snapshot) {
          final userProgress = snapshot.data;

          return CustomScrollView(
            slivers: [
              // Header con gradiente
              SliverToBoxAdapter(
                child: _buildHeader(userProgress),
              ),
              // Lista de lecciones
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // UNIDAD 1 - Básico
                    _buildUnitHeader('Unidad 1', 'Introducción básica',
                        Icons.star, Colors.amber),
                    _buildPathNode(context, 1, 'Napaykuna', Icons.back_hand,
                        Colors.purple, 0, userProgress, 0),
                    _buildPathNode(context, 2, 'Ayllu', Icons.family_restroom,
                        Colors.blue, -40, userProgress, 1),
                    _buildPathNode(context, 3, 'Yupay', Icons.filter_1,
                        Colors.green, 0, userProgress, 2),
                    _buildPathNode(context, 4, 'Llimpi', Icons.palette,
                        Colors.pink, 40, userProgress, 3),
                    _buildPathNode(context, 5, 'Uywakuna', Icons.pets,
                        Colors.orange, 0, userProgress, 4),
                    _buildPathNode(context, 6, 'Mikhuna', Icons.restaurant,
                        Colors.red, -40, userProgress, 5),
                    _buildPathNode(context, 7, 'Pachamama', Icons.eco,
                        Colors.green, 0, userProgress, 6),
                    _buildPathNode(
                        context,
                        8,
                        'Ukhunchik',
                        Icons.accessibility_new,
                        Colors.pink,
                        40,
                        userProgress,
                        7),
                    _buildPathNode(context, 9, 'Wasi', Icons.home, Colors.brown,
                        0, userProgress, 8),
                    _buildPathNode(context, 10, 'Ruray', Icons.directions_run,
                        Colors.blue, -40, userProgress, 9),
                    _buildPathNode(context, 11, 'Pacha', Icons.schedule,
                        Colors.indigo, 0, userProgress, 10),
                    _buildPathNode(context, 12, 'Llaqta', Icons.location_city,
                        Colors.teal, 40, userProgress, 11),

                    // UNIDAD 2 - Intermedio
                    _buildUnitHeader('Unidad 2', 'Nivel intermedio',
                        Icons.rocket_launch, Colors.deepPurple),
                    _buildPathNode(context, 13, 'Sutikuna', Icons.person,
                        Colors.purple, 0, userProgress, 12),
                    _buildPathNode(context, 14, 'Imayna', Icons.star,
                        Colors.amber, -40, userProgress, 13),
                    _buildPathNode(context, 15, 'Tapuykuna', Icons.help_outline,
                        Colors.cyan, 0, userProgress, 14),
                    _buildPathNode(context, 16, 'Sunqu', Icons.favorite,
                        Colors.red, 40, userProgress, 15),
                    _buildPathNode(context, 17, 'Pacha', Icons.cloud,
                        Colors.lightBlue, 0, userProgress, 16),
                    _buildPathNode(context, 18, "P'acha", Icons.checkroom,
                        Colors.deepPurple, -40, userProgress, 17),
                    _buildPathNode(context, 19, "Llank'ay", Icons.work,
                        Colors.blueGrey, 0, userProgress, 18),
                    _buildPathNode(context, 20, 'Puriy', Icons.flight,
                        Colors.orange, 40, userProgress, 19),

                    // UNIDAD 3 - Avanzado
                    _buildUnitHeader('Unidad 3', 'Nivel avanzado',
                        Icons.auto_awesome, Colors.indigo),
                    _buildPathNode(context, 21, 'Qhatu', Icons.shopping_cart,
                        Colors.teal, 0, userProgress, 20),
                    _buildPathNode(context, 22, 'Qhali kay', Icons.local_hospital,
                        Colors.red, -40, userProgress, 21),
                    _buildPathNode(context, 23, 'Raymi', Icons.celebration,
                        Colors.pink, 0, userProgress, 22),
                    _buildPathNode(context, 24, 'Ñan', Icons.directions,
                        Colors.blue, 40, userProgress, 23),
                    _buildPathNode(context, 25, 'Tarpuy', Icons.grass,
                        Colors.green, 0, userProgress, 24),
                    _buildPathNode(context, 26, 'Takiy', Icons.music_note,
                        Colors.purple, -40, userProgress, 25),
                    _buildPathNode(context, 27, 'Willakuy', Icons.menu_book,
                        Colors.brown, 0, userProgress, 26),
                    _buildPathNode(context, 28, 'Hanan Pacha', Icons.nights_stay,
                        Colors.indigo, 40, userProgress, 27),

                    // UNIDAD 4 - Conversacional
                    _buildUnitHeader('Unidad 4', 'Conversacional',
                        Icons.chat, Colors.deepPurple),
                    _buildPathNode(context, 29, 'Antawa', Icons.directions_bus,
                        Colors.orange, 0, userProgress, 28),
                    _buildPathNode(context, 30, 'Mikhuy wasi', Icons.restaurant_menu,
                        Colors.red, -40, userProgress, 29),

                    const SizedBox(height: 40),
                    _buildDialoguesSection(),
                    const SizedBox(height: 30),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(UserProgress? userProgress) {
    final hearts = userProgress?.hearts ?? 5;
    final streak = userProgress?.streak ?? 0;
    final totalXp = userProgress?.totalXp ?? 0;
    final completedLessons = userProgress?.lessonsProgress.values
            .where((lesson) => lesson.isCompleted)
            .length ??
        0;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF58cc02), Color(0xFF46a302)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // App bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.flag_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Curso de Quechua',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                        Text(
                          'ApuGO',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Mini stats
                  _buildMiniStat(
                      Icons.favorite, '$hearts', Colors.red.shade300),
                  const SizedBox(width: 8),
                  _buildMiniStat(
                      Icons.local_fire_department, '$streak', Colors.orange),
                ],
              ),
            ),

            // Stats Card flotante
            Transform.translate(
              offset: const Offset(0, 20),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(context.isDark ? 0.3 : 0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(
                      icon: Icons.favorite,
                      value: '$hearts',
                      label: 'Vidas',
                      color: Colors.red,
                    ),
                    _buildDivider(),
                    _buildStatItem(
                      icon: Icons.local_fire_department,
                      value: '$streak',
                      label: 'Racha',
                      color: Colors.orange,
                    ),
                    _buildDivider(),
                    _buildStatItem(
                      icon: Icons.bolt,
                      value: '$totalXp',
                      label: 'XP Total',
                      color: Colors.amber,
                    ),
                    _buildDivider(),
                    _buildStatItem(
                      icon: Icons.check_circle,
                      value: '$completedLessons',
                      label: 'Lecciones',
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniStat(IconData icon, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: context.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 50,
      color: context.dividerClr,
    );
  }

  Widget _buildDialoguesSection() {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const DialoguesListScreen(),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.purple.shade400, Colors.indigo.shade400],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.purple.withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.chat_bubble_outline,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '💬 Diálogos',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Practica conversaciones reales',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComingSoon() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.purple.shade400, Colors.indigo.shade400],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.purple.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text('🎉', style: TextStyle(fontSize: 30)),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '¡Más unidades pronto!',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Nuevas lecciones en camino...',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showNoHeartsDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: const Text('💔', style: TextStyle(fontSize: 50)),
            ),
            const SizedBox(height: 20),
            const Text(
              '¡Te quedaste sin corazones!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Los corazones se regeneran 1 cada 30 minutos.\n¡Vuelve pronto o practica para mejorar!',
              style: TextStyle(
                color: context.textSecondary,
                fontSize: 15,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'ENTENDIDO',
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

  Widget _buildUnitHeader(
      String title, String subtitle, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(top: 24, bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.1), color.withOpacity(0.05)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color.withOpacity(0.9),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: context.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_forward_ios,
              color: color.withOpacity(0.5), size: 16),
        ],
      ),
    );
  }

  Widget _buildPathNode(
    BuildContext context,
    int lessonNum,
    String title,
    IconData icon,
    Color color,
    double xOffset,
    UserProgress? userProgress,
    int animationIndex,
  ) {
    // Determinar si está desbloqueada basándose en el progreso real
    bool isUnlocked =
        userProgress?.isLessonUnlocked(lessonNum) ?? (lessonNum == 1);
    bool isCompleted = userProgress?.isLessonCompleted(lessonNum) ?? false;
    double progressValue =
        userProgress?.getLessonProgressValue(lessonNum) ?? 0.0;

    Color displayColor = isUnlocked ? color : Colors.grey.shade300;

    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final delay = animationIndex * 0.03;
        final double progress = _animationController.value;
        final double adjustedProgress =
            ((progress - delay) / (1.0 - delay.clamp(0.0, 0.9)))
                .clamp(0.0, 1.0);
        final animationValue = Curves.easeOutBack.transform(adjustedProgress);

        return Transform.translate(
          offset: Offset(0, 30 * (1 - animationValue)),
          child: Opacity(
            opacity: animationValue.clamp(0.0, 1.0),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        child: Transform.translate(
          offset: Offset(xOffset, 0),
          child: Column(
            children: [
              GestureDetector(
                onTap: isUnlocked
                    ? () async {
                        // Verificar corazones antes de iniciar
                        final hearts =
                            await _firestoreService.checkAndRegenerateHearts();
                        if (hearts <= 0 && mounted) {
                          _showNoHeartsDialog();
                          return;
                        }
                        if (!mounted) return;
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LessonScreen(
                              lessonNumber: lessonNum,
                              color: color,
                            ),
                          ),
                        );
                      }
                    : null,
                child: Container(
                  width: 85,
                  height: 85,
                  decoration: BoxDecoration(
                    gradient: isUnlocked
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              displayColor,
                              Color.lerp(displayColor, Colors.black, 0.15)!,
                            ],
                          )
                        : null,
                    color: isUnlocked ? null : displayColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: isUnlocked
                            ? Color.lerp(displayColor, Colors.black, 0.4)!
                                .withOpacity(0.6)
                            : Colors.grey.shade400.withOpacity(0.5),
                        offset: const Offset(0, 6),
                        blurRadius: isUnlocked ? 8 : 0,
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Progress ring
                      SizedBox(
                        width: 75,
                        height: 75,
                        child: CircularProgressIndicator(
                          value: isCompleted ? 1.0 : progressValue,
                          strokeWidth: 4,
                          backgroundColor: Colors.white.withOpacity(0.2),
                          valueColor: AlwaysStoppedAnimation(
                            Colors.white.withOpacity(0.5),
                          ),
                        ),
                      ),
                      // Icon
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          !isUnlocked
                              ? Icons.lock
                              : (isCompleted ? Icons.check : icon),
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color:
                      isUnlocked ? context.textPrimary : context.textSecondary,
                ),
              ),
              if (isCompleted)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star, color: Colors.amber.shade600, size: 16),
                      const SizedBox(width: 2),
                      Text(
                        'Completada',
                        style: TextStyle(
                          color: Colors.amber.shade700,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
