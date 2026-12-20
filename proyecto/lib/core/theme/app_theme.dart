import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Paleta de APUGO, tomada del sistema de diseño de Stitch
/// ("APUGO Design System"): blanco puro como lienzo, turquesa profundo para
/// acciones primarias, celeste turquesa de marca y acentos dorados andinos.
///
/// Los nombres heredados (`primary`, `lightTextPrimary`, ...) se conservan para
/// que toda la app tome la paleta nueva sin cambiar cada pantalla.
class AppColors {
  // ── Marca y roles (iguales en ambos modos) ──────────────────────────────
  /// Celeste principal (cercano al logo): botones, cabeceras y nodos activos.
  static const Color primary = Color(0xFF0096C7);

  /// Borde inferior "táctil" de botones y nodos primarios.
  static const Color primaryDark = Color(0xFF006A8E);

  /// Celeste profundo para texto e íconos pequeños de acento sobre blanco
  /// (contraste AA); los fondos grandes usan [primary] o [brand].
  static const Color primaryText = Color(0xFF00779E);

  /// Celeste turquesa de marca: insignias, barras de progreso, ilustraciones.
  static const Color brand = Color(0xFF00B4D8);

  /// Tinte claro de marca: fondos seleccionados y chips de XP.
  static const Color brandTint = Color(0xFFDBF5FF);

  static const Color secondary = Color(0xFF396472);

  /// Dorado andino (tertiary): logros, ligas y detalles de celebración.
  static const Color tertiary = Color(0xFF914D00);
  static const Color tertiaryContainer = Color(0xFFFFEDE3);
  static const Color onTertiaryContainer = Color(0xFF4D2600);

  static const Color success = Color(0xFF15803D);
  static const Color successContainer = Color(0xFFDCFCE7);
  static const Color onSuccessContainer = Color(0xFF14532D);

  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  /// Racha diaria y recompensas.
  static const Color warning = Color(0xFFD97706);
  static const Color streakContainer = Color(0xFFFEF3C7);
  static const Color onStreakContainer = Color(0xFF78350F);

  /// Información y pistas.
  static const Color info = brand;

  /// Color de cada unidad del camino de aprendizaje (1 a 4).
  static const List<Color> unitColors = [
    primary,
    Color(0xFFE8892B),
    Color(0xFF2E9E57),
    Color(0xFF7A5AC8),
  ];

  static Color unitColor(int unit) =>
      unitColors[(unit - 1).clamp(0, unitColors.length - 1)];

  /// Versión oscura de un color para el borde inferior "táctil".
  static Color depth(Color color) =>
      color == primary ? primaryDark : Color.lerp(color, Colors.black, 0.28)!;

  // ── Modo claro ─────────────────────────────────────────────────────────
  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSurfaceLow = Color(0xFFF5FAFD);
  static const Color lightSurfaceContainer = Color(0xFFECF5F8);
  static const Color lightSurfaceHigh = Color(0xFFE3EFF3);
  static const Color lightSurfaceHighest = Color(0xFFD8E5EA);
  static const Color lightTextPrimary = Color(0xFF171C1F);
  static const Color lightTextSecondary = Color(0xFF3D494D);
  static const Color lightOutline = Color(0xFF6D797E);
  static const Color lightBorder = Color(0xFFD0DCE1);
  static const Color lightNavBar = Color(0xFFFFFFFF);
  static const Color lightSidebar = Color(0xFFFFFFFF);

  // ── Modo oscuro ────────────────────────────────────────────────────────
  static const Color darkPrimary = Color(0xFF4CD6FB);
  // Fondos del modo oscuro original de ApuGO (azul petróleo), conservados.
  static const Color darkBackground = Color(0xFF131F24);
  static const Color darkSurface = Color(0xFF1A2C34);
  static const Color darkCard = Color(0xFF1A2C34);
  static const Color darkSurfaceLow = Color(0xFF172830);
  static const Color darkSurfaceContainer = Color(0xFF1A2C34);
  static const Color darkSurfaceHigh = Color(0xFF223943);
  static const Color darkSurfaceHighest = Color(0xFF2D4A54);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFB4C3C9);
  static const Color darkOutline = Color(0xFF869398);
  static const Color darkBorder = Color(0xFF2D4A54);
  static const Color darkNavBar = Color(0xFF1A2C34);
  static const Color darkSidebar = Color(0xFF1A2C34);

  // ── Legacy: solo modo claro; no usar en código nuevo ──────────────────
  static const Color successLight = successContainer;
  static const Color errorLight = errorContainer;
  static const Color warningLight = streakContainer;
  static const Color textPrimary = lightTextPrimary;
  static const Color textSecondary = lightOutline;
  static const Color background = lightBackground;
  static const Color cardBackground = lightCard;
}

/// Radios del sistema de diseño (sm 8 · DEFAULT 12 · md 16 · lg 20 · xl 28).
class AppRadii {
  static const double sm = 8;
  static const double base = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 28;
  static const double full = 999;
}

/// Retícula de 8 px con paso medio de 4 px.
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double section = 40;
  static const double pageMargin = 20;
}

/// Duraciones de movimiento del sistema de diseño.
class AppMotion {
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Duration surfaceEnter = Duration(milliseconds: 220);
  static const Duration surfaceExit = Duration(milliseconds: 150);
  static const Duration progressFill = Duration(milliseconds: 350);
  static const Curve enterCurve = Cubic(0.2, 0, 0, 1);
  static const Curve progressCurve = Cubic(0.22, 1, 0.36, 1);
}

/// Tipografía: Plus Jakarta Sans (titulares y quechua), Instrument Sans
/// (interfaz) y Spline Sans Mono (contadores). Si la fuente no está
/// disponible, Flutter usa la de respaldo del sistema.
class AppFonts {
  static const String display = 'Plus Jakarta Sans';
  static const String body = 'Instrument Sans';
  static const String mono = 'Spline Sans Mono';
  static const List<String> sansFallback = ['Roboto', 'Arial', 'sans-serif'];
  static const List<String> monoFallback = ['Roboto Mono', 'monospace'];

  static const TextStyle _head = TextStyle(
    fontFamily: display,
    fontFamilyFallback: sansFallback,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle _body = TextStyle(
    fontFamily: body,
    fontFamilyFallback: sansFallback,
  );

  /// Números tabulares para racha, XP, vidas y porcentajes.
  static const TextStyle monoMd = TextStyle(
    fontFamily: mono,
    fontFamilyFallback: monoFallback,
    fontSize: 14,
    height: 18 / 14,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Texto de botones: mayúsculas con espaciado amplio.
  static const TextStyle button = TextStyle(
    fontFamily: display,
    fontFamilyFallback: sansFallback,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.9,
  );

  /// Rótulo corto en mayúsculas (navegación, cabeceras de tarjeta).
  static const TextStyle caps = TextStyle(
    fontFamily: display,
    fontFamilyFallback: sansFallback,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.8,
  );

  static TextTheme textTheme(Color onSurface, Color onSurfaceVariant) =>
      TextTheme(
        displayLarge: _head.copyWith(
            fontSize: 44,
            height: 50 / 44,
            letterSpacing: -0.5,
            color: onSurface),
        displayMedium: _head.copyWith(
            fontSize: 30,
            height: 36 / 30,
            letterSpacing: -0.25,
            color: onSurface),
        headlineLarge: _head.copyWith(
            fontSize: 34,
            height: 40 / 34,
            letterSpacing: -0.25,
            color: onSurface),
        headlineMedium: _head.copyWith(
            fontSize: 24,
            height: 30 / 24,
            letterSpacing: -0.15,
            color: onSurface),
        headlineSmall: _head.copyWith(
            fontSize: 20,
            height: 26 / 20,
            fontWeight: FontWeight.w600,
            color: onSurface),
        titleLarge: _head.copyWith(
            fontSize: 18,
            height: 24 / 18,
            fontWeight: FontWeight.w600,
            color: onSurface),
        titleMedium: _head.copyWith(
            fontSize: 16,
            height: 22 / 16,
            fontWeight: FontWeight.w600,
            color: onSurface),
        titleSmall: _head.copyWith(
            fontSize: 15,
            height: 20 / 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
            color: onSurface),
        bodyLarge:
            _body.copyWith(fontSize: 16, height: 24 / 16, color: onSurface),
        bodyMedium: _body.copyWith(
            fontSize: 14, height: 20 / 14, color: onSurfaceVariant),
        bodySmall: _body.copyWith(
            fontSize: 12, height: 16 / 12, color: onSurfaceVariant),
        labelLarge: _head.copyWith(
            fontSize: 15,
            height: 20 / 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1),
        labelMedium: _body.copyWith(
            fontSize: 13,
            height: 18 / 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
            color: onSurfaceVariant),
        labelSmall: _body.copyWith(
            fontSize: 12,
            height: 16 / 12,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.2,
            color: onSurfaceVariant),
      );
}

class AppTheme {
  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primaryText,
    onPrimary: Colors.white,
    primaryContainer: AppColors.brand,
    onPrimaryContainer: AppColors.primaryDark,
    secondary: AppColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.brandTint,
    onSecondaryContainer: Color(0xFF00414F),
    tertiary: AppColors.tertiary,
    onTertiary: Colors.white,
    tertiaryContainer: AppColors.tertiaryContainer,
    onTertiaryContainer: AppColors.onTertiaryContainer,
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: AppColors.errorContainer,
    onErrorContainer: AppColors.onErrorContainer,
    surface: AppColors.lightSurface,
    onSurface: AppColors.lightTextPrimary,
    surfaceDim: Color(0xFFE3E9EC),
    surfaceBright: Colors.white,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: AppColors.lightSurfaceLow,
    surfaceContainer: AppColors.lightSurfaceContainer,
    surfaceContainerHigh: AppColors.lightSurfaceHigh,
    surfaceContainerHighest: AppColors.lightSurfaceHighest,
    onSurfaceVariant: AppColors.lightTextSecondary,
    outline: AppColors.lightOutline,
    outlineVariant: AppColors.lightBorder,
    inverseSurface: Color(0xFF2B3134),
    onInverseSurface: Color(0xFFECF2F4),
    inversePrimary: AppColors.darkPrimary,
    shadow: Colors.black,
    scrim: Colors.black,
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.darkPrimary,
    onPrimary: Color(0xFF003642),
    primaryContainer: AppColors.brand,
    onPrimaryContainer: AppColors.primaryDark,
    secondary: Color(0xFFA1CDDD),
    onSecondary: Color(0xFF003642),
    secondaryContainer: Color(0xFF1E4C5A),
    onSecondaryContainer: AppColors.brandTint,
    tertiary: Color(0xFFFFB77D),
    onTertiary: AppColors.onTertiaryContainer,
    tertiaryContainer: Color(0xFF6E3900),
    onTertiaryContainer: AppColors.tertiaryContainer,
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: AppColors.onErrorContainer,
    onErrorContainer: AppColors.errorContainer,
    surface: AppColors.darkBackground,
    onSurface: AppColors.darkTextPrimary,
    surfaceDim: AppColors.darkBackground,
    surfaceBright: AppColors.darkSurfaceHigh,
    surfaceContainerLowest: Color(0xFF0F1A1F),
    surfaceContainerLow: AppColors.darkSurfaceLow,
    surfaceContainer: AppColors.darkSurfaceContainer,
    surfaceContainerHigh: AppColors.darkSurfaceHigh,
    surfaceContainerHighest: AppColors.darkSurfaceHighest,
    onSurfaceVariant: AppColors.darkTextSecondary,
    outline: AppColors.darkOutline,
    outlineVariant: AppColors.darkBorder,
    inverseSurface: AppColors.darkTextPrimary,
    onInverseSurface: Color(0xFF2B3134),
    inversePrimary: AppColors.primary,
    shadow: Colors.black,
    scrim: Colors.black,
  );

  static ThemeData get lightTheme => _build(_lightScheme);
  static ThemeData get darkTheme => _build(_darkScheme);

  /// Barras del sistema (Android): transparentes para el modo de borde a
  /// borde, con los íconos en el contraste que corresponde al tema.
  static SystemUiOverlayStyle overlayStyle(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      // Transparente: la barra inferior, el panel de respuesta o el fondo
      // de cada pantalla se ven detrás de la barra de gestos.
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarIconBrightness:
          dark ? Brightness.light : Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    );
  }

  static ThemeData _build(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final text = FontsTheme.text(scheme);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.md),
    );
    // Texto de botón grueso y espaciado, como los botones con relieve.
    final buttonText = AppFonts.button.copyWith(fontSize: 14);
    final border2 = BorderSide(color: scheme.outlineVariant, width: 2);
    // Botón principal: turquesa profundo en claro; en oscuro se mantiene el
    // turquesa de marca para conservar el contraste del texto blanco.
    final buttonBg = isDark ? AppColors.brand : AppColors.primary;
    final buttonFg = isDark ? AppColors.primaryDark : Colors.white;

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.sansFallback,
      textTheme: text,
      dividerColor: scheme.outlineVariant,
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: border2,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: overlayStyle(scheme.brightness),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: isDark ? AppColors.darkNavBar : AppColors.lightNavBar,
        selectedItemColor: scheme.primary,
        unselectedItemColor: scheme.onSurfaceVariant,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? AppColors.darkNavBar : AppColors.lightNavBar,
        indicatorColor:
            isDark ? scheme.secondaryContainer : AppColors.brandTint,
        surfaceTintColor: Colors.transparent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: buttonBg,
          foregroundColor: buttonFg,
          textStyle: buttonText,
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: 14),
          shape: buttonShape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: buttonBg,
          foregroundColor: buttonFg,
          textStyle: buttonText,
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: 14),
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: buttonText,
          side: border2,
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: 14),
          shape: buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: buttonText,
          shape: buttonShape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor:
            isDark ? scheme.surfaceContainerLow : AppColors.lightSurfaceLow,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: border2,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: border2,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.brand, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        selectedColor: isDark ? scheme.secondaryContainer : AppColors.brandTint,
        side: border2,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.base)),
        labelStyle: text.labelMedium,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.brand,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle:
            text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.base)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.lg), side: border2),
        titleTextStyle: text.headlineSmall
            ?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md)),
      ),
      tabBarTheme: TabBarThemeData(
        labelStyle: AppFonts.caps,
        unselectedLabelStyle: AppFonts.caps,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: scheme.outlineVariant,
      ),
    );
  }

  // Legacy - para compatibilidad
  static ThemeData get theme => lightTheme;
}

/// Construye el [TextTheme] a partir del esquema de color.
class FontsTheme {
  static TextTheme text(ColorScheme scheme) =>
      AppFonts.textTheme(scheme.onSurface, scheme.onSurfaceVariant);
}

/// Extension para acceder fácilmente a colores temáticos
extension ThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get scaffoldBg =>
      isDark ? AppColors.darkBackground : AppColors.lightBackground;
  Color get surfaceColor =>
      isDark ? AppColors.darkSurface : AppColors.lightSurface;
  Color get cardColor => isDark ? AppColors.darkCard : AppColors.lightCard;
  Color get textPrimary =>
      isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
  Color get textSecondary =>
      isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
  Color get borderColor =>
      isDark ? AppColors.darkBorder : AppColors.lightBorder;
  Color get fieldColor =>
      isDark ? AppColors.darkSurfaceLow : AppColors.lightSurfaceLow;
  Color get subtleBg =>
      isDark ? AppColors.darkSurfaceLow : AppColors.lightSurfaceLow;
  Color get dividerClr => isDark ? AppColors.darkBorder : AppColors.lightBorder;
  Color get iconDefault =>
      isDark ? AppColors.darkTextSecondary : AppColors.lightOutline;
  Color get sheetBg => isDark ? AppColors.darkSurface : Colors.white;
  Color get handleColor =>
      isDark ? AppColors.darkBorder : AppColors.lightBorder;

  /// Contenedor tonal (surface-container) para paneles y tarjetas suaves.
  Color get surfaceContainer =>
      isDark ? AppColors.darkSurfaceContainer : AppColors.lightSurfaceContainer;

  /// Color de acción primaria legible en el modo actual.
  Color get primaryAction =>
      isDark ? AppColors.darkPrimary : AppColors.primaryText;

  /// Fondo de selección (tinte de marca).
  Color get selectedBg =>
      isDark ? const Color(0xFF1E4C5A) : AppColors.brandTint;
}
