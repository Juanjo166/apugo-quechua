import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/lesson_data.dart';
import '../../models/user_progress.dart';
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
  const AppNavItem(this.icon, this.label);
}

const appNavItems = [
  AppNavItem(Icons.home_rounded, 'Aprender'),
  AppNavItem(Icons.fitness_center_rounded, 'Practicar'),
  AppNavItem(Icons.leaderboard_rounded, 'Ranking'),
  AppNavItem(Icons.person_rounded, 'Perfil'),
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
                  child: ApuLogo(showName: isExpanded),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              for (var i = 0; i < appNavItems.length; i++)
                _SidebarItem(
                  icon: appNavItems[i].icon,
                  label: appNavItems[i].label,
                  isSelected: selectedIndex == i,
                  isExpanded: isExpanded,
                  onTap: () => onNavigate(i),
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
  final bool isSelected;
  final bool isExpanded;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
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
    final color = selected ? context.primaryAction : context.textSecondary;
    final item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: AppMotion.stateChange,
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: EdgeInsets.symmetric(
            horizontal: widget.isExpanded ? AppSpacing.md : 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected
                ? context.selectedBg
                : (_isHovered ? context.subtleBg : Colors.transparent),
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: selected ? AppColors.brand : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize:
                widget.isExpanded ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Icon(widget.icon, color: color, size: 22),
              if (widget.isExpanded) ...[
                const SizedBox(width: AppSpacing.md),
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(color: color),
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
      label: widget.isExpanded ? null : widget.label,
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
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ApuCard(
                tonal: true,
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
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
              ),
              const SizedBox(height: AppSpacing.md),
              ApuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Tu avance', style: text.titleLarge),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                completed >= total
                                    ? '¡Completaste el curso! Allinmi.'
                                    : 'Sigue con tu próxima lección.',
                                style: text.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const ApuMascot(size: 56),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Lecciones',
                            style: AppFonts.monoMd
                                .copyWith(color: context.primaryAction)),
                        Text('$completed / $total',
                            style: AppFonts.monoMd
                                .copyWith(color: context.primaryAction)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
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
              ApuCard(
                tonal: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                            child: Text('Ranking', style: text.titleLarge)),
                        const Icon(Icons.emoji_events_rounded,
                            color: AppColors.tertiary),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Compite con otros estudiantes con el XP de tus '
                      'lecciones.',
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton.icon(
                      onPressed: () => onNavigate(2),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: const Text('Ver ranking'),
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
