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
    1: 'Introducción básica',
    2: 'Nivel intermedio',
    3: 'Nivel avanzado',
    4: 'Conversacional',
  };

  // El catálogo aporta los datos; el ícono de cada nodo es de Aprender. El
  // color sale de la unidad (AppColors.unitColor).
  static const _nodeIcons = {
    1: Icons.back_hand,
    2: Icons.family_restroom,
    3: Icons.filter_1,
    4: Icons.palette,
    5: Icons.pets,
    6: Icons.restaurant,
    7: Icons.eco,
    8: Icons.accessibility_new,
    9: Icons.home,
    10: Icons.directions_run,
    11: Icons.schedule,
    12: Icons.location_city,
    13: Icons.person,
    14: Icons.star,
    15: Icons.help_outline,
    16: Icons.favorite,
    17: Icons.cloud,
    18: Icons.checkroom,
    19: Icons.work,
    20: Icons.flight,
    21: Icons.shopping_cart,
    22: Icons.local_hospital,
    23: Icons.celebration,
    24: Icons.directions,
    25: Icons.grass,
    26: Icons.music_note,
    27: Icons.menu_book,
    28: Icons.nights_stay,
    29: Icons.directions_bus,
    30: Icons.restaurant_menu,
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
    var indexInUnit = 0;
    for (final lesson in catalog.lessons) {
      if (lesson.unit != previousUnit) {
        final subtitle = _unitStyles[lesson.unit] ?? '';
        nodes.add(_buildUnitHeader(lesson.unit, subtitle));
        previousUnit = lesson.unit;
        indexInUnit = 0;
      }
      final icon = _nodeIcons[lesson.id] ?? Icons.star_rounded;
      nodes.add(_buildPathNode(
        lesson.id,
        lesson.subtitle,
        icon,
        AppColors.unitColor(lesson.unit),
        indexInUnit++,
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
              // En el teléfono no hay barra lateral: Diálogos va arriba,
              // a la vista, y no al final de las 30 lecciones.
              if (!ResponsiveUtils.showSidebar(context)) ...[
                const SizedBox(height: 4),
                _buildDialoguesSection(),
                const SizedBox(height: 4),
              ],
              ...nodes,
              // Espacio para que el botón del Tutor IA no tape la última
              // lección.
              // Espacio para el botón flotante y la barra de cristal (extendBody).
              SizedBox(height: 112 + MediaQuery.paddingOf(context).bottom),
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
    final completedLessons = catalog.lessons
        .where((lesson) => userProgress?.isLessonCompleted(lesson.id) ?? false)
        .length;
    final totalLessons = catalog.lessons.length;
    final progressPercent =
        totalLessons == 0 ? 0.0 : completedLessons / totalLessons;
    final nextLesson = _getNextLesson(catalog, userProgress);
    final unit = nextLesson?.unit ?? catalog.lessons.last.unit;
    final color = AppColors.unitColor(unit);
    final depth = AppColors.depth(color);
    final kicker = nextLesson != null
        ? 'Unidad ${nextLesson.unit} · Lección ${nextLesson.id}'
        : 'Curso completado';

    final banner = Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Curso de Quechua',
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadii.md),
            boxShadow: [BoxShadow(color: depth, offset: const Offset(0, 4))],
          ),
          padding: EdgeInsets.fromLTRB(isCompact ? 16 : 20, isCompact ? 14 : 18,
              isCompact ? 16 : 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(kicker.toUpperCase(),
                            semanticsLabel: kicker,
                            style: AppFonts.caps.copyWith(
                                color: Colors.white.withValues(alpha: 0.82))),
                        const SizedBox(height: 4),
                        Text(
                          nextLesson?.title ?? '¡Allinmi! Terminaste el camino',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: isCompact ? 21 : 24),
                        ),
                      ],
                    ),
                  ),
                  if (!isCompact && nextLesson != null) ...[
                    const SizedBox(width: AppSpacing.md),
                    _bannerButton(nextLesson, color, depth),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadii.full),
                    child: LinearProgressIndicator(
                      value: progressPercent.clamp(0.0, 1.0),
                      minHeight: 10,
                      backgroundColor: depth.withValues(alpha: 0.55),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text('${(progressPercent * 100).round()}%',
                    style: AppFonts.caps.copyWith(color: Colors.white)),
              ]),
              const SizedBox(height: 6),
              Text(
                '$completedLessons de $totalLessons lecciones completadas',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              if (isCompact && nextLesson != null) ...[
                const SizedBox(height: 14),
                _bannerButton(nextLesson, color, depth),
              ],
            ],
          ),
        ));

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            isCompact ? 12 : 16, isCompact ? 8 : 16, isCompact ? 12 : 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // En móvil no hay panel derecho: los contadores van arriba.
            if (!ResponsiveUtils.showRightPanel(context)) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const ApuLogo(size: 32, showName: false),
                  ApuStatChip(
                      kind: ApuStatKind.streak,
                      value: '${userProgress?.streak ?? 0}',
                      dense: true),
                  ApuStatChip(
                      kind: ApuStatKind.xp,
                      value: '${userProgress?.totalXp ?? 0}',
                      dense: true),
                  ApuStatChip(
                      kind: ApuStatKind.hearts,
                      value: '${userProgress?.hearts ?? 5}',
                      dense: true),
                ],
              ),
              const SizedBox(height: 12),
            ],
            banner,
          ],
        ),
      ),
    );
  }

  /// Botón del encabezado: mismo color de la unidad con borde más oscuro.
  Widget _bannerButton(CatalogLesson lesson, Color color, Color depth) {
    // El lector de pantalla anuncia a qué lección lleva el botón.
    return Semantics(
        container: true,
        button: true,
        label: 'Siguiente lección ${lesson.title}',
        onTap: () => _openLesson(lesson.id, color),
        excludeSemantics: true,
        child: ApuPressable(
          onTap: () => _openLesson(lesson.id, color),
          color: color,
          borderColor: depth,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.play_arrow_rounded,
                  color: Colors.white, size: 22),
              const SizedBox(width: 6),
              Text('CONTINUAR',
                  style: AppFonts.button.copyWith(color: Colors.white)),
            ],
          ),
        ));
  }

  /// Acceso a Diálogos (en Android no hay barra lateral): tarjeta verde
  /// presionable con el mismo estilo que la lista de conversaciones.
  Widget _buildDialoguesSection() {
    const green = Color(0xFF2E9E57);
    final text = Theme.of(context).textTheme;
    return Padding(
      // La lista ya tiene margen lateral: así alinea con el encabezado.
      padding: EdgeInsets.zero,
      child: Semantics(
        container: true,
        button: true,
        label: 'Diálogos. Practica conversaciones reales',
        child: ApuPressable(
          color: green,
          borderColor: AppColors.depth(green),
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DialoguesListScreen()),
          ),
          child: ExcludeSemantics(
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.forum_rounded,
                      color: Colors.white, size: 28),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('DIÁLOGOS',
                          style: AppFonts.caps.copyWith(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.85))),
                      const SizedBox(height: 2),
                      Text('Practica conversaciones reales',
                          style: text.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: Colors.white, size: 30),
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

  Widget _buildUnitHeader(int unit, String subtitle) {
    return ApuSectionDivider(
      label: 'Unidad $unit · $subtitle',
      color: context.isDark
          ? Color.lerp(AppColors.unitColor(unit), Colors.white, 0.35)
          : AppColors.unitColor(unit),
    );
  }

  /// Desplazamiento horizontal del camino en zigzag según la posición del
  /// nodo dentro de su unidad.
  static const _zigzag = [0.0, -1.0, -1.6, -1.0, 0.0, 1.0, 1.6, 1.0];

  Widget _buildPathNode(
    int lessonNum,
    String title,
    IconData icon,
    Color color,
    int indexInUnit,
    UserProgress? userProgress,
    int animationIndex, {
    bool isCurrent = false,
  }) {
    final isUnlocked =
        userProgress?.isLessonUnlocked(lessonNum) ?? (lessonNum == 1);
    final isCompleted = userProgress?.isLessonCompleted(lessonNum) ?? false;
    final progressValue =
        userProgress?.getLessonProgressValue(lessonNum) ?? 0.0;
    final width = MediaQuery.of(context).size.width;
    final step = width < 430 ? 34.0 : 46.0;
    final xOffset = _zigzag[indexInUnit % _zigzag.length] * step;

    final fill = isUnlocked
        ? color
        : (context.isDark
            ? AppColors.darkSurfaceHighest
            : AppColors.lightSurfaceHigh);
    final depth = isUnlocked
        ? AppColors.depth(color)
        : (context.isDark ? AppColors.darkSurfaceHigh : AppColors.lightBorder);
    final iconColor = isUnlocked
        ? Colors.white
        : (context.isDark ? AppColors.darkOutline : AppColors.lightOutline);

    Widget node = _PathNodeButton(
      gestureKey: ValueKey('catalog-lesson-$lessonNum'),
      onTap: isUnlocked ? () => _openLesson(lessonNum, color) : null,
      fill: fill,
      depth: depth,
      child: Icon(
        !isUnlocked
            ? Icons.lock_rounded
            : (isCompleted ? Icons.check_rounded : icon),
        color: iconColor,
        size: isCompleted ? 38 : 32,
      ),
    );

    if (isCurrent) {
      // Anillo de avance alrededor de la lección actual.
      node = Stack(alignment: Alignment.center, children: [
        SizedBox(
          width: 98,
          height: 98,
          child: CircularProgressIndicator(
            value: progressValue.clamp(0.0, 1.0),
            strokeWidth: 8,
            strokeCap: StrokeCap.round,
            backgroundColor: context.borderColor,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        Padding(padding: const EdgeInsets.only(bottom: 2), child: node),
      ]);
    }

    final column = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isCurrent) ...[
          _StartBubble(color: color),
          const SizedBox(height: 6),
        ],
        node,
        const SizedBox(height: 6),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontFamily: AppFonts.display,
                fontWeight: FontWeight.w700,
                color: isUnlocked ? context.textPrimary : context.textSecondary,
              ),
        ),
      ],
    );

    // La mascota acompaña al camino en el lado libre del zigzag.
    final showMascot = indexInUnit == 2 && width >= 360;

    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final delay = (animationIndex * 0.03).clamp(0.0, 0.9);
        final adjusted = ((_animationController.value - delay) / (1.0 - delay))
            .clamp(0.0, 1.0);
        final v = Curves.easeOutBack.transform(adjusted);
        return Transform.translate(
          offset: Offset(0, 30 * (1 - v)),
          child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (showMascot)
              Positioned(
                right: 0,
                child: Opacity(
                  opacity: isUnlocked ? 1 : 0.55,
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: width < 430 ? 96 : 150,
                      height: width < 430 ? 96 : 150,
                      fit: BoxFit.cover,
                      semanticLabel: 'Mascota cóndor de APUGO',
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            Transform.translate(offset: Offset(xOffset, 0), child: column),
          ],
        ),
      ),
    );
  }
}

/// Nodo circular del camino con borde inferior "táctil" que se hunde.
class _PathNodeButton extends StatefulWidget {
  const _PathNodeButton({
    required this.gestureKey,
    required this.onTap,
    required this.fill,
    required this.depth,
    required this.child,
  });

  /// Clave del detector de toques (las pruebas la usan para ubicar el nodo).
  final Key gestureKey;
  final VoidCallback? onTap;
  final Color fill;
  final Color depth;
  final Widget child;

  @override
  State<_PathNodeButton> createState() => _PathNodeButtonState();
}

class _PathNodeButtonState extends State<_PathNodeButton> {
  static const double _size = 72;
  static const double _lift = 7;
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap == null || v == _down) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final drop = _down ? _lift : 0.0;
    return GestureDetector(
      key: widget.gestureKey,
      onTap: widget.onTap,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: MouseRegion(
        cursor:
            widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: SizedBox(
          width: _size,
          height: _size * 0.92 + _lift,
          child: Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _size * 0.92,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.depth,
                  borderRadius: const BorderRadius.all(
                      Radius.elliptical(_size / 2, _size * 0.46)),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 70),
              left: 0,
              right: 0,
              top: drop,
              height: _size * 0.92,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: widget.fill,
                  borderRadius: const BorderRadius.all(
                      Radius.elliptical(_size / 2, _size * 0.46)),
                ),
                child: widget.child,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Globo "EMPEZAR" sobre la lección actual, con una pequeña punta.
class _StartBubble extends StatelessWidget {
  const _StartBubble({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final border = context.borderColor;
    final textColor =
        context.isDark ? Color.lerp(color, Colors.white, 0.35)! : color;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(AppRadii.base),
          border: Border.all(color: border, width: 2),
        ),
        child:
            Text('EMPEZAR', style: AppFonts.button.copyWith(color: textColor)),
      ),
      Transform.translate(
        offset: const Offset(0, -2),
        child: CustomPaint(
          size: const Size(18, 9),
          painter: _BubbleTipPainter(fill: context.cardColor, border: border),
        ),
      ),
    ]);
  }
}

class _BubbleTipPainter extends CustomPainter {
  _BubbleTipPainter({required this.fill, required this.border});

  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0);
    canvas.drawPath(
        path,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.drawRect(
        Rect.fromLTWH(1.5, -1, size.width - 3, 2.2), Paint()..color = fill);
    canvas.drawPath(
        Path()
          ..moveTo(1.6, 0)
          ..lineTo(size.width / 2, size.height - 2.2)
          ..lineTo(size.width - 1.6, 0)
          ..close(),
        Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_BubbleTipPainter old) =>
      old.fill != fill || old.border != border;
}
