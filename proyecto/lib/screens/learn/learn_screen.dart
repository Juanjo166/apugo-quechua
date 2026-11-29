import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../models/lesson_catalog.dart';
import '../../models/user_progress.dart';
import '../../services/backend/backend_failure.dart';
import '../../services/firestore_service.dart';
import '../../services/lesson_catalog_repository.dart';
import '../../widgets/apugo_ui.dart';
import '../../widgets/loading_states.dart';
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
    1: ('Nivel básico', Icons.star, Colors.amber),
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
                child: LoadingMascot(message: 'Cargando catálogo...'));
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
                Text(
                  'No se pudo cargar el catálogo',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                ErrorState(message: message, onRetry: _reloadCatalog),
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
    final nextLesson = _getNextLesson(catalog, progress);
    int? previousUnit;
    for (final lesson in catalog.lessons) {
      if (lesson.unit != previousUnit) {
        final (subtitle, _, _) = _unitStyles[lesson.unit]!;
        nodes.add(_buildUnitHeader('Unidad ${lesson.unit}', subtitle));
        previousUnit = lesson.unit;
      }
      final (icon, _, offset) = _nodeStyles[lesson.id]!;
      nodes.add(_buildPathNode(
        lesson.id,
        lesson.subtitle,
        icon,
        offset,
        progress,
        lesson.id - 1,
        isCurrent: lesson.id == nextLesson?.id,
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
    final text = Theme.of(context).textTheme;
    final isCompact = MediaQuery.of(context).size.width < 430;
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
    final unitLabel = nextLesson != null
        ? 'Curso de Quechua · Unidad ${nextLesson.unit} · '
            '${_unitStyles[nextLesson.unit]!.$1}'
        : 'Curso de Quechua';
    final nextLessonSubtitle = nextLesson != null
        ? 'Siguiente lección · ${nextLesson.subtitle}'
        : 'Repasa diálogos o vuelve a tus lecciones favoritas';
    final openNext = nextLesson != null
        ? () => _openLesson(nextLesson.id, AppColors.primary)
        : null;
    final pad = isCompact ? AppSpacing.md : AppSpacing.lg;

    final continueButton = Material(
      color: AppColors.brand,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.md),
        onTap: openNext,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                nextLesson != null
                    ? Icons.play_arrow_rounded
                    : Icons.verified_rounded,
                color: AppColors.primaryDark,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                nextLesson != null ? 'Continuar' : 'Listo',
                style: text.labelLarge?.copyWith(color: AppColors.primaryDark),
              ),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(pad, pad, pad, AppSpacing.sm),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Barra superior móvil: en web estos datos están en el panel derecho.
            if (!ResponsiveUtils.isDesktop(context)) ...[
              Row(
                children: [
                  const ApuLogo(size: 30, showName: false),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text('Quechua',
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium),
                  ),
                  ApuStatChip(
                      kind: ApuStatKind.streak, value: '$streak', dense: true),
                  const SizedBox(width: AppSpacing.xs),
                  ApuStatChip(
                      kind: ApuStatKind.xp, value: '$totalXp', dense: true),
                  const SizedBox(width: AppSpacing.xs),
                  ApuStatChip(
                      kind: ApuStatKind.hearts, value: '$hearts', dense: true),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            // Tarjeta destacada de la unidad actual (turquesa profundo).
            Semantics(
              button: openNext != null,
              label: nextLesson != null
                  ? 'Siguiente leccion $nextLessonTitle'
                  : 'Ya completaste el recorrido',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: openNext,
                child: Container(
                  padding: EdgeInsets.all(pad),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  unitLabel,
                                  style: text.labelMedium?.copyWith(
                                      color:
                                          Colors.white.withValues(alpha: 0.9)),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  nextLessonTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: (isCompact
                                          ? text.headlineSmall
                                          : text.headlineMedium)
                                      ?.copyWith(color: Colors.white),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  nextLessonSubtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodyMedium?.copyWith(
                                      color:
                                          Colors.white.withValues(alpha: 0.9)),
                                ),
                              ],
                            ),
                          ),
                          if (!isCompact) ...[
                            const SizedBox(width: AppSpacing.md),
                            continueButton,
                          ],
                        ],
                      ),
                      if (isCompact) ...[
                        const SizedBox(height: AppSpacing.md),
                        Align(
                            alignment: Alignment.centerLeft,
                            child: continueButton),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$completedLessons de $totalLessons lecciones completadas',
                              style: AppFonts.monoMd
                                  .copyWith(color: Colors.white, fontSize: 13),
                            ),
                          ),
                          Text(
                            '${(progressPercent * 100).round()}%',
                            style:
                                AppFonts.monoMd.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.full),
                        child: LinearProgressIndicator(
                          value: progressPercent.clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                          valueColor:
                              const AlwaysStoppedAnimation(AppColors.brand),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDialoguesSection() {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const DialoguesListScreen(),
              ),
            );
          },
          child: ApuCard(
            tonal: true,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppColors.tertiaryContainer,
                    borderRadius: BorderRadius.circular(AppRadii.base),
                  ),
                  child: const Icon(Icons.forum_rounded,
                      color: AppColors.tertiary, size: 26),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Diálogos', style: text.titleLarge),
                      const SizedBox(height: 2),
                      Text('Practica conversaciones reales',
                          style: text.bodyMedium),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded,
                    color: context.primaryAction, size: 22),
              ],
            ),
          ),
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

  /// Separador de unidad: línea fina con el nombre al centro.
  Widget _buildUnitHeader(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.lg),
      child: Row(
        children: [
          Expanded(child: Divider(color: context.borderColor)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text(
              '$title · $subtitle',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontFamily: AppFonts.display, color: context.textSecondary),
            ),
          ),
          Expanded(child: Divider(color: context.borderColor)),
        ],
      ),
    );
  }

  /// Nodo de lección: completada (turquesa con check), actual (turquesa
  /// profundo con anillo y estrella) o bloqueada (gris con candado).
  Widget _buildPathNode(
    int lessonNum,
    String title,
    IconData icon,
    double xOffset,
    UserProgress? userProgress,
    int animationIndex, {
    required bool isCurrent,
  }) {
    final isUnlocked =
        userProgress?.isLessonUnlocked(lessonNum) ?? (lessonNum == 1);
    final isCompleted = userProgress?.isLessonCompleted(lessonNum) ?? false;
    final text = Theme.of(context).textTheme;
    final dark = context.isDark;
    final lockedBg =
        dark ? AppColors.darkSurfaceHigh : AppColors.lightSurfaceHigh;

    final (Color fill, Color edge, Color iconColor, IconData nodeIcon) =
        !isUnlocked
            ? (
                lockedBg,
                context.borderColor,
                context.textSecondary,
                Icons.lock_rounded
              )
            : isCurrent
                ? (
                    AppColors.primary,
                    AppColors.primaryDark,
                    Colors.white,
                    Icons.star_rounded
                  )
                : isCompleted
                    ? (
                        AppColors.brand,
                        AppColors.primary,
                        AppColors.primaryDark,
                        Icons.check_rounded
                      )
                    : (
                        AppColors.brand,
                        AppColors.primary,
                        AppColors.primaryDark,
                        icon
                      );
    final size = isCurrent ? 80.0 : 64.0;

    Widget node = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        // Borde inferior táctil de 4 px, sin sombras difusas.
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 4))],
      ),
      child: Icon(nodeIcon, color: iconColor, size: isCurrent ? 36 : 28),
    );
    if (isCurrent) {
      node = Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.brand, width: 2),
        ),
        child: node,
      );
    }

    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final delay = animationIndex * 0.03;
        final double progress = _animationController.value;
        final double adjustedProgress =
            ((progress - delay) / (1.0 - delay.clamp(0.0, 0.9)))
                .clamp(0.0, 1.0);
        final animationValue = Curves.easeOutCubic.transform(adjustedProgress);

        return Transform.translate(
          offset: Offset(0, 24 * (1 - animationValue)),
          child: Opacity(
            opacity: animationValue.clamp(0.0, 1.0),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Transform.translate(
          offset: Offset(xOffset, 0),
          child: Column(
            children: [
              if (isCurrent) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: context.selectedBg,
                    borderRadius: BorderRadius.circular(AppRadii.full),
                    border: Border.all(color: AppColors.brand),
                  ),
                  child: Text('Lección actual',
                      style: text.labelMedium?.copyWith(
                          fontFamily: AppFonts.display,
                          color: context.primaryAction)),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Semantics(
                button: isUnlocked,
                enabled: isUnlocked,
                label: !isUnlocked
                    ? 'Lección $lessonNum bloqueada: $title'
                    : isCompleted
                        ? 'Lección $lessonNum completada: $title'
                        : 'Empezar lección $lessonNum: $title',
                child: GestureDetector(
                  key: ValueKey('catalog-lesson-$lessonNum'),
                  onTap: isUnlocked
                      ? () => _openLesson(lessonNum, AppColors.primary)
                      : null,
                  child: MouseRegion(
                    cursor: isUnlocked
                        ? SystemMouseCursors.click
                        : SystemMouseCursors.forbidden,
                    child: node,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ExcludeSemantics(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: isCurrent
                      ? text.titleLarge
                      : text.labelMedium?.copyWith(
                          color: isUnlocked
                              ? context.textPrimary
                              : context.textSecondary),
                ),
              ),
              if (isCompleted && !isCurrent)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('Completada',
                      style:
                          text.labelSmall?.copyWith(color: AppColors.success)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
