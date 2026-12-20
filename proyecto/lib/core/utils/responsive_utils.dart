import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/lesson_data.dart';
import '../../models/user_progress.dart';
import '../../screens/chatbot/chatbot_screen.dart';
import '../../screens/dialogue/dialogues_list_screen.dart';
import '../../screens/teacher/teacher_entry_screen.dart';
import '../../services/backend/backend_config.dart';
import '../../services/backend/teacher_access.dart';
import '../../services/firestore_service.dart';
import '../../widgets/apugo_ui.dart';
import '../../widgets/button_3d.dart';

/// Breakpoints para diseño responsive
class Breakpoints {
  static const double mobile = 768;
  static const double tablet = 1024;
  static const double desktop = 1200;
}

/// Enum para tipos de dispositivo
enum DeviceType { mobile, tablet, desktop }

/// Utilidades responsive
class ResponsiveUtils {
  /// Obtiene el tipo de dispositivo basado en el ancho de pantalla
  static DeviceType getDeviceType(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < Breakpoints.mobile) {
      return DeviceType.mobile;
    } else if (width < Breakpoints.tablet) {
      return DeviceType.tablet;
    } else {
      return DeviceType.desktop;
    }
  }

  /// Verifica si es móvil
  static bool isMobile(BuildContext context) =>
      getDeviceType(context) == DeviceType.mobile;

  /// Verifica si es tablet o mayor
  static bool isTabletOrLarger(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= Breakpoints.mobile;
  }

  /// Verifica si es desktop
  static bool isDesktop(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= Breakpoints.tablet;
  }

  /// Escritorio amplio: barra lateral con texto.
  static bool isWideDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= Breakpoints.desktop;

  /// Verifica si debe mostrar sidebar
  static bool showSidebar(BuildContext context) => isTabletOrLarger(context);

  /// Verifica si debe mostrar panel derecho
  static bool showRightPanel(BuildContext context) => isDesktop(context);

  /// Ancho del sidebar
  static double getSidebarWidth(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width >= Breakpoints.desktop) {
      return 240; // Desktop: sidebar completo con texto
    } else {
      return 80; // Tablet: solo iconos
    }
  }

  /// Ancho del panel derecho
  static double getRightPanelWidth(BuildContext context) => 320;

  /// Ancho máximo del contenido central
  static double getMaxContentWidth(BuildContext context) => 700;

  /// Verifica si es web o desktop (pantalla grande) - LEGACY
  static bool isLargeScreen(BuildContext context) => isTabletOrLarger(context);
}

/// Widget wrapper para pantallas standalone - pasa el child directamente.
/// El contenido se constrañe con [ResponsiveBody] dentro del body del Scaffold,
/// para que el fondo (gradients, scaffold bg) llene toda la pantalla.
class ResponsiveWrapper extends StatelessWidget {
  final Widget child;
  final Color? backgroundColor;
  final bool showBorder;
  final double? maxWidth;
  final bool centerContent;

  const ResponsiveWrapper({
    super.key,
    required this.child,
    this.backgroundColor,
    this.showBorder = true,
    this.maxWidth,
    this.centerContent = true,
  });

  @override
  Widget build(BuildContext context) {
    return child;
  }
}

/// Centra y limita el ancho del contenido en pantallas grandes.
/// Se usa DENTRO del body de un Scaffold para que el fondo se extienda full-width.
class ResponsiveBody extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveBody({
    super.key,
    required this.child,
    this.maxWidth = 600,
  });

  @override
  Widget build(BuildContext context) {
    final isWide = ResponsiveUtils.isTabletOrLarger(context);
    if (!isWide) return child;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Elemento de navegación compartido por la barra lateral (web) y la barra
/// inferior (móvil).
class AppNavItem {
  final IconData icon;
  final String label;

  /// Color propio del ícono, para que cada sección se reconozca de un vistazo.
  final Color color;
  const AppNavItem(this.icon, this.label, this.color);
}

const appNavItems = [
  AppNavItem(Icons.home_rounded, 'Aprender', AppColors.primary),
  AppNavItem(Icons.fitness_center_rounded, 'Practicar', Color(0xFF7A5AC8)),
  AppNavItem(Icons.emoji_events_rounded, 'Ranking', Color(0xFFE8A317)),
  AppNavItem(Icons.person_rounded, 'Perfil', Color(0xFFE8892B)),
];

/// Layout web de APUGO: barra lateral fija, columna central enfocada y panel
/// derecho opcional de progreso (diseño de Stitch, hasta tres zonas).
class WebLayout extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onNavigate;
  final Widget child;
  final Widget? rightPanel;

  /// Usuario actual para la tarjeta de perfil de la barra lateral.
  final UserProgress? user;

  /// Botón flotante del Scaffold. Se sitúa sobre el panel derecho, fuera del
  /// ConstrainedBox del contenido central.
  final Widget? floatingActionButton;

  const WebLayout({
    super.key,
    required this.selectedIndex,
    required this.onNavigate,
    required this.child,
    this.rightPanel,
    this.user,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final showSidebar = ResponsiveUtils.showSidebar(context);
    final showRightPanel = ResponsiveUtils.showRightPanel(context);
    final sidebarWidth = ResponsiveUtils.getSidebarWidth(context);
    final rightPanelWidth = ResponsiveUtils.getRightPanelWidth(context);
    final isExpanded = ResponsiveUtils.isWideDesktop(context);

    if (!showSidebar) {
      // Móvil: solo el contenido (el bottom nav se maneja en HomeScreen)
      return child;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: floatingActionButton,
      body: Row(
        children: [
          _Sidebar(
            selectedIndex: selectedIndex,
            onNavigate: onNavigate,
            width: sidebarWidth,
            isExpanded: isExpanded,
            user: user,
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: ResponsiveUtils.getMaxContentWidth(context),
                ),
                child: child,
              ),
            ),
          ),
          if (showRightPanel && rightPanel != null)
            SizedBox(width: rightPanelWidth, child: rightPanel),
        ],
      ),
    );
  }
}

/// Barra lateral de navegación: logotipo, secciones y tarjeta del usuario.
class _Sidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onNavigate;
  final double width;
  final bool isExpanded;
  final UserProgress? user;

  const _Sidebar({
    required this.selectedIndex,
    required this.onNavigate,
    required this.width,
    required this.isExpanded,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: context.isDark ? AppColors.darkSidebar : AppColors.lightSidebar,
        border: Border(right: BorderSide(color: context.borderColor)),
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isExpanded ? AppSpacing.md : AppSpacing.sm,
            vertical: AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: isExpanded
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: isExpanded ? AppSpacing.sm : 0),
                child: Align(
                  alignment:
                      isExpanded ? Alignment.centerLeft : Alignment.center,
                  child: _Wordmark(expanded: isExpanded),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              for (var i = 0; i < appNavItems.length; i++)
                _SidebarItem(
                  color: appNavItems[i].color,
                  icon: appNavItems[i].icon,
                  label: appNavItems[i].label,
                  isSelected: selectedIndex == i,
                  isExpanded: isExpanded,
                  onTap: () => onNavigate(i),
                ),
              // Herramientas que abren una pantalla propia, no una pestaña.
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Divider(color: context.borderColor, thickness: 2),
              ),
              _SidebarItem(
                color: const Color(0xFF00A6C8),
                icon: Icons.smart_toy_rounded,
                label: 'Tutor IA',
                isSelected: false,
                isExpanded: isExpanded,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => const ChatbotScreen(),
                )),
              ),
              _SidebarItem(
                color: const Color(0xFF2E9E57),
                icon: Icons.forum_rounded,
                label: 'Diálogos',
                isSelected: false,
                isExpanded: isExpanded,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const DialoguesListScreen(),
                )),
              ),
              // Clases (profesor / alumno): mismo criterio que el perfil, solo
              // con backend configurado o con un rol ya asignado.
              if (_classesVisible)
                _SidebarItem(
                  color: const Color(0xFFD9608C),
                  icon: Icons.school_rounded,
                  label: switch (TeacherAccess().role) {
                    'admin' => 'Administración',
                    'teacher' => 'Mis clases',
                    'student' => 'Mis clases',
                    _ => 'Clases',
                  },
                  isSelected: false,
                  isExpanded: isExpanded,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const TeacherEntryScreen(),
                  )),
                ),
              const Spacer(),
              if (isExpanded && (user?.email ?? '').isNotEmpty)
                _UserCard(
                    name: FirestoreService.displayNameFromEmail(user!.email)),
            ],
          ),
        ),
      ),
    );
  }
}

bool get _classesVisible {
  if (TeacherAccess().role != null) return true;
  try {
    return BackendConfig.fromEnvironment().isEnabled;
  } catch (_) {
    return false;
  }
}

/// Logotipo y nombre "apugo" en el color de marca, como marca denominativa.
class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const ApuLogo(showName: false, size: 36),
      if (expanded) ...[
        const SizedBox(width: 8),
        Flexible(
            child: Text('apugo',
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(
                  fontFamily: AppFonts.display,
                  fontFamilyFallback: AppFonts.sansFallback,
                  fontWeight: FontWeight.w700,
                  fontSize: 28,
                  letterSpacing: -0.5,
                  color: context.isDark
                      ? AppColors.darkPrimary
                      : AppColors.primary,
                ))),
      ],
    ]);
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.subtleBg,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: context.selectedBg,
            child: Text(
              name.characters.first.toUpperCase(),
              style: text.titleMedium?.copyWith(color: context.primaryAction),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelMedium?.copyWith(
                        color: context.textPrimary,
                        fontFamily: AppFonts.display)),
                Text('Quechua Chanka', style: text.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Elemento de la barra lateral.
class _SidebarItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isSelected;
  final bool isExpanded;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.isSelected,
    required this.isExpanded,
    required this.onTap,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.isSelected;
    // Cada sección usa su propio color; en oscuro se aclara para el contraste.
    final accent = context.isDark
        ? Color.lerp(widget.color, Colors.white, 0.3)!
        : AppColors.depth(widget.color);
    final item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: AppMotion.stateChange,
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: EdgeInsets.symmetric(
            horizontal: widget.isExpanded ? 14 : 10,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: selected
                ? widget.color.withValues(alpha: context.isDark ? 0.2 : 0.12)
                : (_isHovered
                    ? widget.color.withValues(alpha: 0.08)
                    : Colors.transparent),
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: selected ? widget.color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            mainAxisSize:
                widget.isExpanded ? MainAxisSize.max : MainAxisSize.min,
            children: [
              // Ícono "ilustrado": placa con degradado y relieve inferior.
              Container(
                width: 38,
                height: 38,
                margin: const EdgeInsets.only(bottom: 3),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(widget.color, Colors.white, 0.25)!,
                      widget.color,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: [
                    BoxShadow(
                        color: AppColors.depth(widget.color),
                        offset: const Offset(0, 3)),
                  ],
                ),
                child: Icon(widget.icon, color: Colors.white, size: 22),
              ),
              if (widget.isExpanded) ...[
                const SizedBox(width: 14),
                Flexible(
                  child: Text(
                    widget.label.toUpperCase(),
                    semanticsLabel: widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.caps.copyWith(
                      fontSize: 14,
                      color: selected ? accent : context.textPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      excludeSemantics: true,
      child: widget.isExpanded
          ? item
          : Tooltip(message: widget.label, child: item),
    );
  }
}

/// Panel derecho: racha, XP y vidas reales del usuario, avance del curso y
/// acceso al ranking.
class RightStatsPanel extends StatelessWidget {
  /// Progreso actual; `null` mientras carga (se muestran guiones).
  final UserProgress? progress;
  final ValueChanged<int> onNavigate;

  const RightStatsPanel({
    super.key,
    required this.progress,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        final data = progress;
        final text = Theme.of(context).textTheme;
        final completed = data?.completedLessonsCount ?? 0;
        final total = LessonData.lessons.length;
        final accent =
            context.isDark ? AppColors.darkPrimary : AppColors.primary;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.md, AppSpacing.lg, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  ApuStatChip(
                      kind: ApuStatKind.streak,
                      value: data == null ? '–' : '${data.streak}'),
                  ApuStatChip(
                      kind: ApuStatKind.xp,
                      value: data == null ? '–' : _thousands(data.totalXp)),
                  ApuStatChip(
                      kind: ApuStatKind.hearts,
                      value: data == null ? '–' : '${data.hearts}'),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ApuCard(
                padding: const EdgeInsets.all(AppSpacing.md + 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const ApuCapsLabel('Tu curso'),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                completed >= total
                                    ? '¡Completaste el curso!'
                                    : 'Sigue con tu próxima lección',
                                style: text.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text('$completed de $total lecciones',
                                  style: text.bodyMedium),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const ApuMascot(size: 60),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ApuProgressBar(value: total == 0 ? 0 : completed / total),
                    const SizedBox(height: AppSpacing.md),
                    Button3D(
                      text: 'Continuar',
                      color: AppColors.primary,
                      onPressed: () => onNavigate(0),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _DailyGoalsCard(progress: data, onSeeAll: () => onNavigate(1)),
              const SizedBox(height: AppSpacing.md),
              ApuCard(
                padding: const EdgeInsets.all(AppSpacing.md + 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const ApuCapsLabel('Ranking'),
                              const SizedBox(height: AppSpacing.xs),
                              Text('¡Compite esta semana!',
                                  style: text.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700)),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                  'Gana XP en tus lecciones y sube en la '
                                  'tabla de tu grupo.',
                                  style: text.bodyMedium),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Icon(Icons.emoji_events_rounded,
                            size: 52,
                            color: const Color(0xFFE8A317)
                                .withValues(alpha: 0.95)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Button3D.outlined(
                      text: 'Ver ranking',
                      color: accent,
                      onPressed: () => onNavigate(2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static String _thousands(int value) {
    final digits = value.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }
}

/// Metas diarias calculadas con el progreso real del usuario (sin datos
/// nuevos en el servidor): practicar hoy, completar lecciones hoy y lograr
/// una lección sin errores.
class _DailyGoalsCard extends StatelessWidget {
  const _DailyGoalsCard({required this.progress, required this.onSeeAll});

  final UserProgress? progress;
  final VoidCallback onSeeAll;

  static bool _isToday(DateTime? d) {
    if (d == null) return false;
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final today = p?.lessonsProgress.values
            .where((l) => _isToday(l.lastCompletedAt))
            .toList() ??
        const [];
    final goals = [
      (
        Icons.bolt_rounded,
        AppColors.warning,
        'Practica hoy',
        _isToday(p?.lastActivityAt) ? 1 : 0,
        1
      ),
      (
        Icons.menu_book_rounded,
        AppColors.primary,
        'Completa 2 lecciones',
        today.length.clamp(0, 2),
        2
      ),
      (
        Icons.verified_rounded,
        const Color(0xFF2E9E57),
        'Termina una lección sin errores',
        today.any((l) => l.isPerfect) ? 1 : 0,
        1
      ),
    ];
    final text = Theme.of(context).textTheme;
    return ApuCard(
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text('Desafíos del día',
                  style:
                      text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            ),
            InkWell(
              onTap: onSeeAll,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: ApuCapsLabel('Practicar',
                    color: context.isDark
                        ? AppColors.darkPrimary
                        : AppColors.primary),
              ),
            ),
          ]),
          for (final (icon, color, label, done, target) in goals) ...[
            const SizedBox(height: AppSpacing.md),
            Row(children: [
              Icon(icon, color: color, size: 34),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Stack(alignment: Alignment.center, children: [
                      ApuProgressBar(value: done / target, height: 16),
                      Text('$done / $target',
                          style: AppFonts.caps.copyWith(
                              fontSize: 11,
                              color: done >= target
                                  ? Colors.white
                                  : context.textPrimary)),
                    ]),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                done >= target
                    ? Icons.check_circle_rounded
                    : Icons.card_giftcard_rounded,
                color: done >= target
                    ? const Color(0xFF2E9E57)
                    : const Color(0xFFE8A317),
                size: 28,
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Widget responsive que construye diferente UI según el dispositivo
class ResponsiveBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, DeviceType deviceType) builder;
  final Widget? mobile;
  final Widget? tablet;
  final Widget? desktop;

  const ResponsiveBuilder({
    super.key,
    required this.builder,
    this.mobile,
    this.tablet,
    this.desktop,
  });

  @override
  Widget build(BuildContext context) {
    final deviceType = ResponsiveUtils.getDeviceType(context);

    if (mobile != null || tablet != null || desktop != null) {
      switch (deviceType) {
        case DeviceType.desktop:
          return desktop ?? tablet ?? mobile ?? builder(context, deviceType);
        case DeviceType.tablet:
          return tablet ?? mobile ?? builder(context, deviceType);
        case DeviceType.mobile:
          return mobile ?? builder(context, deviceType);
      }
    }

    return builder(context, deviceType);
  }
}
