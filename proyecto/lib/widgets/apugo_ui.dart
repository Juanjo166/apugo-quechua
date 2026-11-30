import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Componentes del sistema de diseño APUGO (Stitch): insignias numéricas,
/// tarjetas con borde sutil, logotipo y barra de progreso.

enum ApuStatKind { streak, xp, hearts, crowns }

/// Insignia redondeada con un contador en tipografía mono tabular.
class ApuStatChip extends StatelessWidget {
  const ApuStatChip({
    super.key,
    required this.kind,
    required this.value,
    this.dense = false,
  });

  final ApuStatKind kind;
  final String value;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final (IconData icon, Color bg, Color fg, String label) = switch (kind) {
      ApuStatKind.streak => (
          Icons.local_fire_department_rounded,
          dark ? const Color(0xFF3D2A0A) : AppColors.streakContainer,
          dark ? const Color(0xFFFCD34D) : AppColors.onStreakContainer,
          'Racha',
        ),
      ApuStatKind.xp => (
          Icons.bolt_rounded,
          context.selectedBg,
          context.primaryAction,
          'XP',
        ),
      ApuStatKind.hearts => (
          Icons.favorite_rounded,
          dark ? AppColors.onErrorContainer : AppColors.errorContainer,
          dark ? AppColors.errorContainer : AppColors.onErrorContainer,
          'Vidas',
        ),
      ApuStatKind.crowns => (
          Icons.workspace_premium_rounded,
          dark ? const Color(0xFF6E3900) : AppColors.tertiaryContainer,
          dark ? AppColors.tertiaryContainer : AppColors.onTertiaryContainer,
          'Coronas',
        ),
    };
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: dense ? 14 : 16, color: fg),
            const SizedBox(width: AppSpacing.xs),
            Text(value, style: AppFonts.monoMd.copyWith(color: fg)),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta plana: superficie, borde de 1 px en outline-variant y radio 20.
class ApuCard extends StatelessWidget {
  const ApuCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.tonal = false,
    this.highlighted = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Usa surface-container-low en lugar de blanco.
  final bool tonal;

  /// Borde y fondo de selección (tinte de marca).
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: highlighted
            ? context.selectedBg
            : tonal
                ? context.subtleBg
                : context.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: highlighted ? AppColors.brand : context.borderColor,
        ),
      ),
      child: child,
    );
  }
}

/// Logotipo oficial (assets/images/apugo_logo.png) y la marca "APUGO".
class ApuLogo extends StatelessWidget {
  const ApuLogo({super.key, this.showName = true, this.size = 36});

  final bool showName;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/apugo_logo.png',
          width: size,
          height: size,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'Logotipo de APUGO',
          errorBuilder: (_, __, ___) => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.brand,
              borderRadius: BorderRadius.circular(size * 0.24),
            ),
            child: Icon(Icons.landscape_rounded,
                color: Colors.white, size: size * 0.6),
          ),
        ),
        if (showName) ...[
          const SizedBox(width: AppSpacing.sm),
          Text(
            'APUGO',
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(color: context.primaryAction),
          ),
        ],
      ],
    );
  }
}

/// Pantalla de carga con el mismo diseño que la de `web/index.html`, para que
/// el arranque web y la preparación de la cuenta se vean como una sola carga.
class ApuSplash extends StatelessWidget {
  const ApuSplash({super.key, this.message = 'Cargando...'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ApuLogo(size: 72, showName: false),
          const SizedBox(height: 12),
          Text('APUGO',
              style: Theme.of(context)
                  .textTheme
                  .headlineLarge
                  ?.copyWith(color: context.primaryAction)),
          const SizedBox(height: AppSpacing.md),
          const SizedBox(
            width: 44,
            height: 44,
            child: CircularProgressIndicator(
                strokeWidth: 4, color: AppColors.brand),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(message,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: context.primaryAction)),
        ]),
      ),
    );
  }
}

/// Mascota cóndor de APUGO en un recuadro claro con borde sutil.
class ApuMascot extends StatelessWidget {
  const ApuMascot({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.subtleBg,
        borderRadius: BorderRadius.circular(AppRadii.md * size / 64),
        border: Border.all(color: context.borderColor),
      ),
      padding: EdgeInsets.all(size * 0.06),
      child: ClipOval(
        child: Image.asset(
          'assets/images/logo.png',
          fit: BoxFit.cover,
          semanticLabel: 'Mascota cóndor de APUGO',
          errorBuilder: (_, __, ___) => Icon(Icons.landscape_rounded,
              color: AppColors.brand, size: size * 0.5),
        ),
      ),
    );
  }
}

/// Barra de progreso del sistema (pista surface-highest, relleno de marca).
class ApuProgressBar extends StatelessWidget {
  const ApuProgressBar({super.key, required this.value, this.height = 12});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.full),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0.0, 1.0)),
        duration: AppMotion.progressFill,
        curve: AppMotion.progressCurve,
        builder: (context, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          color: AppColors.brand,
          backgroundColor: context.isDark
              ? AppColors.darkSurfaceHighest
              : AppColors.lightSurfaceHighest,
        ),
      ),
    );
  }
}
