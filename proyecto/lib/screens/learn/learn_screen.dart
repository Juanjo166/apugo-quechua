import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/lesson_catalog.dart';
import '../../models/user_progress.dart';
import '../../services/backend/backend_failure.dart';
import '../../services/firestore_service.dart';
import '../../services/lesson_catalog_repository.dart';
import '../dialogue/dialogues_list_screen.dart';
import '../lesson/lesson_screen.dart';

class LearnScreen extends StatefulWidget {
  final LessonCatalogRepository? catalogRepository;
  final Stream<UserProgress?>? progressStream;
  final Future<void> Function(int lessonId, Color color)? onOpenLesson;

  const LearnScreen({
    super.key,
    this.catalogRepository,
    this.progressStream,
    this.onOpenLesson,
  });

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen>
    with SingleTickerProviderStateMixin {
  static const _unitStyles = {
    1: ('Introducción básica', Icons.star, Colors.amber),
    2: ('Nivel intermedio', Icons.rocket_launch, Colors.deepPurple),
    3: ('Nivel avanzado', Icons.auto_awesome, Colors.indigo),
    4: ('Conversacional', Icons.chat, Colors.deepPurple),
  };

  // El catalogo aporta datos; la geometria y los iconos son de Aprender.
  static const _nodeStyles = {
    1: (Icons.back_hand, Colors.purple, 0.0),
    2: (Icons.family_restroom, Colors.blue, -40.0),
    3: (Icons.filter_1, Colors.green, 0.0),
    4: (Icons.palette, Colors.pink, 40.0),
    5: (Icons.pets, Colors.orange, 0.0),
    6: (Icons.restaurant, Colors.red, -40.0),
    7: (Icons.eco, Colors.green, 0.0),
    8: (Icons.accessibility_new, Colors.pink, 40.0),
    9: (Icons.home, Colors.brown, 0.0),
    10: (Icons.directions_run, Colors.blue, -40.0),
    11: (Icons.schedule, Colors.indigo, 0.0),
    12: (Icons.location_city, Colors.teal, 40.0),
    13: (Icons.person, Colors.purple, 0.0),
    14: (Icons.star, Colors.amber, -40.0),
    15: (Icons.help_outline, Colors.cyan, 0.0),
    16: (Icons.favorite, Colors.red, 40.0),
    17: (Icons.cloud, Colors.lightBlue, 0.0),
    18: (Icons.checkroom, Colors.deepPurple, -40.0),
    19: (Icons.work, Colors.blueGrey, 0.0),
    20: (Icons.flight, Colors.orange, 40.0),
    21: (Icons.shopping_cart, Colors.teal, 0.0),
    22: (Icons.local_hospital, Colors.red, -40.0),
    23: (Icons.celebration, Colors.pink, 0.0),
    24: (Icons.directions, Colors.blue, 40.0),
    25: (Icons.grass, Colors.green, 0.0),
    26: (Icons.music_note, Colors.purple, -40.0),
    27: (Icons.menu_book, Colors.brown, 0.0),
    28: (Icons.nights_stay, Colors.indigo, 40.0),
    29: (Icons.directions_bus, Colors.orange, 0.0),
    30: (Icons.restaurant_menu, Colors.red, -40.0),
  };

  late final AnimationController _animationController;
  late final Stream<UserProgress?> _progressStream;
  late Future<LessonCatalog> _catalogLoad;
  int _catalogGeneration = 0;
  bool _usingFallback = false;

  @override
  void initState() {
    super.initState();
    _progressStream =
        widget.progressStream ?? FirestoreService().userProgressStream();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _catalogLoad = _loadCatalog();
  }

  Future<LessonCatalog> _loadCatalog() async {
    final generation = ++_catalogGeneration;
    final repository = _usingFallback
        ? const BundledLessonCatalogRepository()
        : widget.catalogRepository ?? LessonCatalogRepository.fromEnvironment();
    final catalog = await repository.load();
    if (mounted && generation == _catalogGeneration) {
      _animationController.forward();
    }
    return catalog;
  }

  void _reloadCatalog({bool useLocal = false}) {
    setState(() {
      _usingFallback = _usingFallback || useLocal;
      _animationController.reset();
      _catalogLoad = _loadCatalog();
    });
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
      body: FutureBuilder<LessonCatalog>(
        future: _catalogLoad,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Cargando catálogo...'),
                ],
              ),
            );
          }
          if (snapshot.hasError) return _buildCatalogError(snapshot.error);

          final catalog = snapshot.requireData;
          return StreamBuilder<UserProgress?>(
            stream: _progressStream,
            builder: (context, progress) =>
                _buildCourse(catalog, progress.data),
          );
        },
      ),
    );
  }

  Widget _buildCatalogError(Object? error) {
    final message = error is BackendFailure
        ? error.message
        : 'No se pudo cargar el catálogo de lecciones.';
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 44),
                const SizedBox(height: 16),
                Text(
                  'No se pudo cargar el catálogo',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _reloadCatalog,
                  child: const Text('Reintentar'),
                ),
                if (!_usingFallback)
                  TextButton(
                    onPressed: () => _reloadCatalog(useLocal: true),
                    child: const Text('Usar catálogo local'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCourse(LessonCatalog catalog, UserProgress? progress) {
    final nodes = <Widget>[];
    int? previousUnit;
    for (final lesson in catalog.lessons) {
      if (lesson.unit != previousUnit) {
        final (subtitle, icon, color) = _unitStyles[lesson.unit]!;
        nodes.add(
            _buildUnitHeader('Unidad ${lesson.unit}', subtitle, icon, color));
        previousUnit = lesson.unit;
      }
      final (icon, color, offset) = _nodeStyles[lesson.id]!;
      nodes.add(_buildPathNode(
        lesson.id,
        lesson.subtitle,
        icon,
        color,
        offset,
        progress,
        lesson.id - 1,
      ));
    }
    return CustomScrollView(
      slivers: [
        if (_usingFallback)
          const SliverToBoxAdapter(
            child: ListTile(
              leading: Icon(Icons.offline_bolt_outlined),
              title: Text('Usando el catálogo local'),
            ),
          ),
        SliverToBoxAdapter(child: _buildHeader(catalog, progress)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              ...nodes,
              const SizedBox(height: 40),
              _buildDialoguesSection(),
              const SizedBox(height: 30),
            ]),
          ),
        ),
      ],
    );
  }

  CatalogLesson? _getNextLesson(LessonCatalog catalog, UserProgress? progress) {
    for (final lesson in catalog.lessons) {
      final unlocked =
          progress?.isLessonUnlocked(lesson.id) ?? (lesson.id == 1);
      if (unlocked && !(progress?.isLessonCompleted(lesson.id) ?? false)) {
        return lesson;
      }
    }
    return null;
  }

  Future<void> _openLesson(int lessonNumber, Color color) async {
    final openLesson = widget.onOpenLesson;
    if (openLesson != null) {
      await openLesson(lessonNumber, color);
      return;
    }
    final hearts = await FirestoreService().checkAndRegenerateHearts();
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

  Widget _buildHeader(LessonCatalog catalog, UserProgress? userProgress) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 430;
    final isVeryCompact = screenWidth < 380;
    final isUltraCompact = screenWidth < 360;
    final hearts = userProgress?.hearts ?? 5;
    final streak = userProgress?.streak ?? 0;
    final totalXp = userProgress?.totalXp ?? 0;
    final completedLessons = catalog.lessons
        .where((lesson) => userProgress?.isLessonCompleted(lesson.id) ?? false)
        .length;
    final totalLessons = catalog.lessons.length;
    final progressPercent =
        totalLessons == 0 ? 0.0 : completedLessons / totalLessons;
    final nextLesson = _getNextLesson(catalog, userProgress);
    final nextLessonTitle = nextLesson?.title ?? 'Curso completado';
    final nextLessonSubtitle = nextLesson != null
        ? 'Unidad ${nextLesson.unit} · Sigue tu camino'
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
                                ? () => _openLesson(
                                    nextLesson.id, AppColors.primary)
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
                key: ValueKey('catalog-lesson-$lessonNum'),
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
