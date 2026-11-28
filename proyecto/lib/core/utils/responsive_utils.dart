import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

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

/// Layout principal para web tipo Duolingo
/// Sidebar izquierdo + Contenido central + Panel derecho (opcional)
class WebLayout extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onNavigate;
  final Widget child;
  final Widget? rightPanel;

  /// Botón flotante del Scaffold. Se sitúa sobre el panel derecho, fuera del
  /// ConstrainedBox del contenido central.
  final Widget? floatingActionButton;

  const WebLayout({
    super.key,
    required this.selectedIndex,
    required this.onNavigate,
    required this.child,
    this.rightPanel,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final showSidebar = ResponsiveUtils.showSidebar(context);
    final showRightPanel = ResponsiveUtils.showRightPanel(context);
    final sidebarWidth = ResponsiveUtils.getSidebarWidth(context);
    final rightPanelWidth = ResponsiveUtils.getRightPanelWidth(context);
    final isExpanded = ResponsiveUtils.isDesktop(context);

    if (!showSidebar) {
      // Móvil: solo el contenido (el bottom nav se maneja en HomeScreen)
      return child;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: floatingActionButton,
      body: Row(
        children: [
          // Sidebar izquierdo
          _Sidebar(
            selectedIndex: selectedIndex,
            onNavigate: onNavigate,
            width: sidebarWidth,
            isExpanded: isExpanded,
          ),

          // Contenido central
          Expanded(
            child: Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: ResponsiveUtils.getMaxContentWidth(context),
                  ),
                  child: child,
                ),
              ),
            ),
          ),

          // Panel derecho (solo en desktop)
          if (showRightPanel && rightPanel != null)
            SizedBox(
              width: rightPanelWidth,
              child: rightPanel,
            ),
        ],
      ),
    );
  }
}

/// Sidebar de navegación estilo Duolingo
class _Sidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onNavigate;
  final double width;
  final bool isExpanded;

  const _Sidebar({
    required this.selectedIndex,
    required this.onNavigate,
    required this.width,
    required this.isExpanded,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final sidebarColor =
        isDark ? AppColors.darkSidebar : AppColors.lightSidebar;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: sidebarColor,
        border: Border(
          right: BorderSide(
            color: borderColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Logo
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: isExpanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Text(
                        '🦙',
                        style: TextStyle(fontSize: 24),
                      ),
                    ),
                  ),
                  if (isExpanded) ...[
                    const SizedBox(width: 12),
                    Text(
                      'ApuGo',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Items de navegación
            _SidebarItem(
              icon: Icons.home_rounded,
              label: 'APRENDER',
              isSelected: selectedIndex == 0,
              isExpanded: isExpanded,
              onTap: () => onNavigate(0),
            ),
            _SidebarItem(
              icon: Icons.fitness_center_rounded,
              label: 'PRACTICAR',
              isSelected: selectedIndex == 1,
              isExpanded: isExpanded,
              onTap: () => onNavigate(1),
            ),
            _SidebarItem(
              icon: Icons.emoji_events_rounded,
              label: 'LIGAS',
              isSelected: selectedIndex == 2,
              isExpanded: isExpanded,
              onTap: () => onNavigate(2),
            ),
            _SidebarItem(
              icon: Icons.person_rounded,
              label: 'PERFIL',
              isSelected: selectedIndex == 3,
              isExpanded: isExpanded,
              onTap: () => onNavigate(3),
            ),

            const Spacer(),

            // Más opciones
            if (isExpanded)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Aprende Quechua',
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.5),
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Item del sidebar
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final hoverColor = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.black.withValues(alpha: 0.05);

    final color = widget.isSelected
        ? AppColors.primary
        : (_isHovered ? textColor : textColor.withValues(alpha: 0.7));

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: EdgeInsets.symmetric(
            horizontal: widget.isExpanded ? 12 : 8,
            vertical: 4,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: widget.isExpanded ? 16 : 12,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            color: widget.isSelected
                ? AppColors.primary.withValues(alpha: 0.15)
                : (_isHovered ? hoverColor : Colors.transparent),
            borderRadius: BorderRadius.circular(12),
            border: widget.isSelected
                ? Border.all(color: AppColors.primary.withValues(alpha: 0.3))
                : null,
          ),
          child: Row(
            mainAxisAlignment: widget.isExpanded
                ? MainAxisAlignment.start
                : MainAxisAlignment.center,
            children: [
              Icon(widget.icon, color: color, size: 26),
              if (widget.isExpanded) ...[
                const SizedBox(width: 16),
                Text(
                  widget.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight:
                        widget.isSelected ? FontWeight.bold : FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Panel derecho con estadísticas estilo Duolingo
class RightStatsPanel extends StatelessWidget {
  final int streak;
  final int xp;
  final int hearts;
  final int leaguePosition;
  final String leagueName;

  const RightStatsPanel({
    super.key,
    this.streak = 0,
    this.xp = 0,
    this.hearts = 5,
    this.leaguePosition = 1,
    this.leagueName = 'Bronce',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;

    return Container(
      color: bgColor,
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          children: [
            // Stats superiores
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _StatBadge(
                  icon: Icons.local_fire_department,
                  value: streak.toString(),
                  color: Colors.orange,
                ),
                _StatBadge(
                  icon: Icons.bolt,
                  value: xp.toString(),
                  color: Colors.amber,
                ),
                _StatBadge(
                  icon: Icons.favorite,
                  value: hearts.toString(),
                  color: Colors.red,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Liga card
            _PanelCard(
              title: 'División $leagueName',
              trailing: TextButton(
                onPressed: () {},
                child: const Text(
                  'VER LIGAS',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.emoji_events,
                      color: Colors.amber,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Estás en el puesto #$leaguePosition',
                          style: TextStyle(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          leaguePosition <= 10
                              ? '¡Vas muy bien!'
                              : 'Sigue practicando',
                          style: TextStyle(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Desafíos del día
            _PanelCard(
              title: 'Desafíos del día',
              trailing: TextButton(
                onPressed: () {},
                child: const Text(
                  'VER TODOS',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              child: Column(
                children: [
                  const _ChallengeItem(
                    icon: Icons.bolt,
                    iconColor: Colors.amber,
                    title: 'Gana 10 XP',
                    progress: 0,
                    total: 10,
                  ),
                  const SizedBox(height: 12),
                  const _ChallengeItem(
                    icon: Icons.check_circle,
                    iconColor: AppColors.primary,
                    title: 'Completa 2 lecciones',
                    progress: 0,
                    total: 2,
                  ),
                  const SizedBox(height: 12),
                  _ChallengeItem(
                    icon: Icons.local_fire_department,
                    iconColor: Colors.orange,
                    title: 'Mantén tu racha',
                    progress: streak > 0 ? 1 : 0,
                    total: 1,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color color;

  const _StatBadge({
    required this.icon,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }
}

class _PanelCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;

  const _PanelCard({
    required this.title,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  title,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Flexible(flex: 2, child: trailing!),
              ],
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _ChallengeItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final int progress;
  final int total;

  const _ChallengeItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.progress,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final isComplete = progress >= total;

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress / total,
                  backgroundColor: textSecondary.withValues(alpha: 0.2),
                  valueColor: AlwaysStoppedAnimation(
                    isComplete ? AppColors.primary : iconColor,
                  ),
                  minHeight: 8,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$progress / $total',
          style: TextStyle(
            color: textSecondary,
            fontSize: 12,
          ),
        ),
        if (isComplete) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Icon(Icons.check, color: Colors.white, size: 14),
          ),
        ],
      ],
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
