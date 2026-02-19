import 'package:flutter/material.dart';

/// Breakpoints para diseño responsive
class Breakpoints {
  static const double mobile = 600;
  static const double tablet = 900;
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

  /// Verifica si es tablet
  static bool isTablet(BuildContext context) =>
      getDeviceType(context) == DeviceType.tablet;

  /// Verifica si es desktop
  static bool isDesktop(BuildContext context) =>
      getDeviceType(context) == DeviceType.desktop;

  /// Verifica si es web o desktop (pantalla grande)
  static bool isLargeScreen(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= Breakpoints.mobile;
  }

  /// Obtiene el ancho máximo del contenido basado en el dispositivo
  static double getMaxContentWidth(BuildContext context) {
    final deviceType = getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return double.infinity;
      case DeviceType.tablet:
        return 600;
      case DeviceType.desktop:
        return 500; // Ancho tipo móvil para apps
    }
  }

  /// Obtiene el padding horizontal basado en el dispositivo
  static double getHorizontalPadding(BuildContext context) {
    final deviceType = getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 16;
      case DeviceType.tablet:
        return 24;
      case DeviceType.desktop:
        return 32;
    }
  }

  /// Obtiene el número de columnas para grids
  static int getGridColumns(BuildContext context) {
    final deviceType = getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 2;
      case DeviceType.tablet:
        return 3;
      case DeviceType.desktop:
        return 4;
    }
  }

  /// Escala un valor basado en el ancho de pantalla
  static double scaleValue(BuildContext context, double value) {
    final width = MediaQuery.of(context).size.width;
    if (width < Breakpoints.mobile) {
      return value;
    } else if (width < Breakpoints.tablet) {
      return value * 1.1;
    } else {
      return value * 1.2;
    }
  }

  /// Obtiene el tamaño de fuente escalado
  static double getFontSize(BuildContext context, double baseSize) {
    final deviceType = getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return baseSize;
      case DeviceType.tablet:
        return baseSize * 1.1;
      case DeviceType.desktop:
        return baseSize * 1.15;
    }
  }
}

/// Widget que centra y limita el ancho del contenido en pantallas grandes
/// Simula una vista de app móvil en desktop/web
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
    final isLarge = ResponsiveUtils.isLargeScreen(context);
    final contentMaxWidth = maxWidth ?? ResponsiveUtils.getMaxContentWidth(context);

    if (!isLarge || !centerContent) {
      return child;
    }

    return Container(
      color: backgroundColor ?? const Color(0xFF1a1a2e),
      child: Center(
        child: Container(
          constraints: BoxConstraints(maxWidth: contentMaxWidth),
          decoration: showBorder
              ? BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ],
                  borderRadius: isLarge
                      ? const BorderRadius.vertical(
                          top: Radius.circular(20),
                          bottom: Radius.circular(20),
                        )
                      : null,
                )
              : null,
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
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

    // Si se proporcionan widgets específicos, usarlos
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

/// Scaffold responsive que aplica el wrapper automáticamente
class ResponsiveScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final Color? backgroundColor;
  final bool wrapBody;

  const ResponsiveScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.backgroundColor,
    this.wrapBody = true,
  });

  @override
  Widget build(BuildContext context) {
    final isLarge = ResponsiveUtils.isLargeScreen(context);

    if (!isLarge || !wrapBody) {
      return Scaffold(
        appBar: appBar,
        body: body,
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
        backgroundColor: backgroundColor,
      );
    }

    // En pantallas grandes, envolvemos todo el Scaffold
    return ResponsiveWrapper(
      child: Scaffold(
        appBar: appBar,
        body: body,
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
        backgroundColor: backgroundColor,
      ),
    );
  }
}

/// Extension para facilitar el uso de responsive en cualquier widget
extension ResponsiveExtension on Widget {
  Widget responsive({
    double? maxWidth,
    bool showBorder = true,
    Color? backgroundColor,
  }) {
    return Builder(
      builder: (context) {
        if (!ResponsiveUtils.isLargeScreen(context)) {
          return this;
        }
        return ResponsiveWrapper(
          maxWidth: maxWidth,
          showBorder: showBorder,
          backgroundColor: backgroundColor,
          child: this,
        );
      },
    );
  }
}
