import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/lesson_data.dart';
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
                    _buildPathNode(
                        context,
                        22,
                        'Qhali kay',
                        Icons.local_hospital,
                        Colors.red,
                        -40,
                        userProgress,
                        21),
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
                    _buildPathNode(context, 28, 'Hanan Pacha',
                        Icons.nights_stay, Colors.indigo, 40, userProgress, 27),

                    // UNIDAD 4 - Conversacional
                    _buildUnitHeader('Unidad 4', 'Conversacional', Icons.chat,
                        Colors.deepPurple),
                    _buildPathNode(context, 29, 'Antawa', Icons.directions_bus,
                        Colors.orange, 0, userProgress, 28),
                    _buildPathNode(
                        context,
                        30,
                        'Mikhuy wasi',
                        Icons.restaurant_menu,
                        Colors.red,
                        -40,
                        userProgress,
                        29),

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

  int? _getNextLessonNumber(UserProgress? userProgress) {
    for (final lesson in LessonData.lessons) {
      final lessonNumber = lesson['id'] as int;
      final isUnlocked =
          userProgress?.isLessonUnlocked(lessonNumber) ?? (lessonNumber == 1);
      final isCompleted =
          userProgress?.isLessonCompleted(lessonNumber) ?? false;

      if (isUnlocked && !isCompleted) {
        return lessonNumber;
      }
    }

    return null;
  }

  String _getUnitLabel(int lessonNumber) {
    if (lessonNumber <= 12) return 'Unidad 1';
    if (lessonNumber <= 20) return 'Unidad 2';
    if (lessonNumber <= 28) return 'Unidad 3';
    return 'Unidad 4';
  }

  Future<void> _openLesson(int lessonNumber, Color color) async {
    final hearts = await _firestoreService.checkAndRegenerateHearts();
    if (hearts <= 0 && mounted) {
      _showNoHeartsDialog();
      return;
    }

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LessonScreen(
          lessonNumber: lessonNumber,
          color: color,
        ),
      ),
    );
  }

  Widget _buildHeader(UserProgress? userProgress) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 430;
    final isVeryCompact = screenWidth < 380;
    final isUltraCompact = screenWidth < 360;
    final hearts = userProgress?.hearts ?? 5;
    final streak = userProgress?.streak ?? 0;
    final totalXp = userProgress?.totalXp ?? 0;
    final completedLessons = userProgress?.completedLessonsCount ?? 0;
    final totalLessons = LessonData.lessons.length;
    final progressPercent =
        totalLessons == 0 ? 0.0 : completedLessons / totalLessons;
    final nextLesson = _getNextLessonNumber(userProgress);
    final nextLessonTitle = nextLesson != null
        ? LessonData.getLessonTitle(nextLesson)
        : 'Curso completado';
    final nextLessonSubtitle = nextLesson != null
        ? '${_getUnitLabel(nextLesson)} · Sigue tu camino'
        : 'Repasa dialogos o vuelve a tus lecciones favoritas';

    return Container(
      margin: EdgeInsets.fromLTRB(
        isCompact ? 8 : 12,
        isCompact ? 8 : 12,
        isCompact ? 8 : 12,
        0,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF58cc02), Color(0xFF46a302)],
        ),
        borderRadius: BorderRadius.circular(isCompact ? 28 : 32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.24 : 0.10),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned(
              top: -42,
              right: -24,
              child: Container(
                width: isCompact ? 118 : 150,
                height: isCompact ? 118 : 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              top: 110,
              left: -40,
              child: Container(
                width: isCompact ? 72 : 100,
                height: isCompact ? 72 : 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.yellow.withValues(alpha: 0.12),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                isCompact ? 16 : 20,
                isCompact ? 12 : 16,
                isCompact ? 16 : 20,
                isCompact ? 18 : 28,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(isCompact ? 7 : 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius:
                              BorderRadius.circular(isCompact ? 12 : 14),
                        ),
                        child: Icon(
                          Icons.terrain_rounded,
                          color: Colors.white,
                          size: isCompact ? 18 : 24,
                        ),
                      ),
                      SizedBox(width: isCompact ? 10 : 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Curso de Quechua',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: isCompact ? 16 : 20,
                              ),
                            ),
                            Text(
                              'ApuGO',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: isCompact ? 11.5 : 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildMiniStat(
                          Icons.favorite, '$hearts', Colors.red.shade300),
                      SizedBox(width: isCompact ? 6 : 8),
                      _buildMiniStat(
                        Icons.local_fire_department,
                        '$streak',
                        Colors.orange,
                      ),
                    ],
                  ),
                  SizedBox(height: isCompact ? 12 : 20),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 10 : 12,
                        vertical: isCompact ? 5 : 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$completedLessons de $totalLessons lecciones completadas',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: isCompact ? 12.5 : 16,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: isCompact ? 10 : 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Sigue tu camino',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isCompact ? 22 : 30,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                      ),
                    ),
                  ),
                  SizedBox(height: isCompact ? 6 : 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Tu progreso queda claro, tu siguiente paso tambien.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isCompact ? 13 : 15,
                        height: 1.35,
                      ),
                    ),
                  ),
                  SizedBox(height: isCompact ? 12 : 18),
                  Container(
                    padding: EdgeInsets.all(isCompact ? 12 : 18),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(isCompact ? 22 : 24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.insights_rounded,
                              color: Colors.white,
                              size: isCompact ? 16 : 18,
                            ),
                            SizedBox(width: isCompact ? 6 : 8),
                            Text(
                              'Progreso general',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: isCompact ? 12.5 : 14,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${(progressPercent * 100).round()}%',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: isCompact ? 12.5 : 14,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: isCompact ? 8 : 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progressPercent.clamp(0.0, 1.0),
                            minHeight: isCompact ? 7 : 10,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.18),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        ),
                        SizedBox(height: isCompact ? 10 : 16),
                        Container(
                          padding: EdgeInsets.all(isCompact ? 12 : 18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                                BorderRadius.circular(isCompact ? 20 : 22),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.10),
                                blurRadius: 18,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: nextLesson != null
                                ? () =>
                                    _openLesson(nextLesson, AppColors.primary)
                                : null,
                            child: isCompact
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: isUltraCompact ? 42 : 44,
                                            height: isUltraCompact ? 42 : 44,
                                            decoration: BoxDecoration(
                                              color: AppColors.primary
                                                  .withValues(alpha: 0.10),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            child: Icon(
                                              nextLesson != null
                                                  ? Icons.play_arrow_rounded
                                                  : Icons.verified_rounded,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  nextLesson != null
                                                      ? 'Siguiente leccion'
                                                      : 'Ya completaste el recorrido',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        context.textSecondary,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  nextLessonTitle,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: isUltraCompact
                                                        ? 14
                                                        : isVeryCompact
                                                            ? 15
                                                            : 16,
                                                    fontWeight: FontWeight.bold,
                                                    color: context.textPrimary,
                                                    height: 1.15,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  nextLessonSubtitle,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color:
                                                        context.textSecondary,
                                                    height: 1.3,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Align(
                                        alignment: isUltraCompact
                                            ? Alignment.center
                                            : Alignment.centerRight,
                                        child: SizedBox(
                                          width: isUltraCompact
                                              ? double.infinity
                                              : null,
                                          child: _buildContinuePill(
                                            nextLesson != null
                                                ? 'Continuar'
                                                : 'Listo',
                                            compact: true,
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : Row(
                                    children: [
                                      Container(
                                        width: 52,
                                        height: 52,
                                        decoration: BoxDecoration(
                                          color: AppColors.primary
                                              .withValues(alpha: 0.10),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: Icon(
                                          nextLesson != null
                                              ? Icons.play_arrow_rounded
                                              : Icons.verified_rounded,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              nextLesson != null
                                                  ? 'Siguiente leccion'
                                                  : 'Ya completaste el recorrido',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: context.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              nextLessonTitle,
                                              style: TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                                color: context.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              nextLessonSubtitle,
                                              style: TextStyle(
                                                color: context.textSecondary,
                                                height: 1.35,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      _buildContinuePill(
                                        nextLesson != null
                                            ? 'Continuar'
                                            : 'Listo',
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(0, isCompact ? 12 : 18),
                    child: Container(
                      margin:
                          EdgeInsets.symmetric(horizontal: isCompact ? 0 : 6),
                      padding: EdgeInsets.all(isCompact ? 12 : 20),
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        borderRadius:
                            BorderRadius.circular(isCompact ? 20 : 24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: context.isDark ? 0.24 : 0.10,
                            ),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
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
                            compact: isCompact,
                          ),
                          _buildDivider(compact: isCompact),
                          _buildStatItem(
                            icon: Icons.local_fire_department,
                            value: '$streak',
                            label: 'Racha',
                            color: Colors.orange,
                            compact: isCompact,
                          ),
                          _buildDivider(compact: isCompact),
                          _buildStatItem(
                            icon: Icons.bolt,
                            value: '$totalXp',
                            label: 'XP Total',
                            color: Colors.amber,
                            compact: isCompact,
                          ),
                          _buildDivider(compact: isCompact),
                          _buildStatItem(
                            icon: Icons.check_circle,
                            value: '$completedLessons',
                            label: 'Lecciones',
                            color: AppColors.primary,
                            compact: isCompact,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 42),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinuePill(String label, {bool compact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 18 : 16,
        vertical: compact ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: compact ? 14 : 15,
        ),
      ),
    );
  }

  Widget _buildMiniStat(IconData icon, String value, Color color) {
    final isCompact = MediaQuery.of(context).size.width < 430;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 8 : 10,
        vertical: isCompact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: isCompact ? 14 : 16),
          SizedBox(width: isCompact ? 3 : 4),
          Text(
            value,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: isCompact ? 13 : 14,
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
    bool compact = false,
  }) {
    return Column(
      children: [
        Container(
          padding: EdgeInsets.all(compact ? 7 : 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: compact ? 18 : 20),
        ),
        SizedBox(height: compact ? 6 : 8),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: compact ? 16 : 18,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: context.textSecondary,
            fontSize: compact ? 11 : 12,
          ),
        ),
      ],
    );
  }

  Widget _buildDivider({bool compact = false}) {
    return Container(
      width: 1,
      height: compact ? 42 : 50,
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
              color: Colors.purple.withValues(alpha: 0.3),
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
                color: Colors.white.withValues(alpha: 0.2),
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
                color: Colors.white.withValues(alpha: 0.2),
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

  // ignore: unused_element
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
            color: Colors.purple.withValues(alpha: 0.3),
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
              color: Colors.white.withValues(alpha: 0.2),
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
          colors: [
            color.withValues(alpha: 0.1),
            color.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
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
                    color: color.withValues(alpha: 0.9),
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
              color: color.withValues(alpha: 0.5), size: 16),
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
                onTap: isUnlocked ? () => _openLesson(lessonNum, color) : null,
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
                                .withValues(alpha: 0.6)
                            : Colors.grey.shade400.withValues(alpha: 0.5),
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
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          valueColor: AlwaysStoppedAnimation(
                            Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                      // Icon
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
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
