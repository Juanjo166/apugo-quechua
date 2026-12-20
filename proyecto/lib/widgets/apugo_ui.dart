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
    // Estilo de barra superior: ícono a color y número en negrita, sin
    // fondo, como los contadores de los cursos gamificados.
    final (IconData icon, Color color, String label) = switch (kind) {
      ApuStatKind.streak => (
          Icons.local_fire_department_rounded,
          AppColors.warning,
          'Racha'
        ),
      ApuStatKind.xp => (
          Icons.bolt_rounded,
          dark ? AppColors.darkPrimary : AppColors.primary,
          'XP'
        ),
      ApuStatKind.hearts => (
          Icons.favorite_rounded,
          const Color(0xFFE5484D),
          'Vidas'
        ),
      ApuStatKind.crowns => (
          Icons.workspace_premium_rounded,
          const Color(0xFFE8A317),
          'Coronas'
        ),
    };
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: dense ? 4 : 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: dense ? 22 : 26, color: color),
            const SizedBox(width: 6),
            Text(value,
                style: AppFonts.button.copyWith(
                    fontSize: dense ? 15 : 17, letterSpacing: 0, color: color)),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta plana: superficie, borde de 2 px en outline-variant y radio 16.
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
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: highlighted ? AppColors.brand : context.borderColor,
          width: 2,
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
  const ApuProgressBar(
      {super.key, required this.value, this.height = 12, this.color});

  final double value;
  final double height;

  /// Color del relleno; por defecto, el de marca.
  final Color? color;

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
          color: color ?? AppColors.brand,
          backgroundColor: context.isDark
              ? AppColors.darkSurfaceHighest
              : AppColors.lightSurfaceHighest,
        ),
      ),
    );
  }
}

/// Rótulo pequeño en mayúsculas para encabezar tarjetas ("RANKING").
class ApuCapsLabel extends StatelessWidget {
  const ApuCapsLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        semanticsLabel: text,
        style: AppFonts.caps.copyWith(color: color ?? context.textSecondary),
      );
}

/// Separador con texto centrado entre dos líneas, para dividir unidades.
class ApuSectionDivider extends StatelessWidget {
  const ApuSectionDivider({super.key, required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final line =
        Expanded(child: Container(height: 2, color: context.borderColor));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      // En teléfonos angostos el título largo de la unidad ocupa como máximo
      // el 70 % del ancho y se ajusta en varias líneas; las líneas laterales
      // siempre llenan el resto, así el título queda centrado.
      child: LayoutBuilder(
        builder: (context, box) => Row(children: [
          line,
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.7),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: color ?? context.textSecondary,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ),
          line,
        ]),
      ),
    );
  }
}

/// Superficie presionable con borde de 2 px y borde inferior de 4 px que se
/// hunde al tocarla: opciones de ejercicio, modos de práctica y fichas.
class ApuPressable extends StatefulWidget {
  const ApuPressable({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.borderColor,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.radius = AppRadii.md,
    this.depth = 4,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double depth;

  @override
  State<ApuPressable> createState() => _ApuPressableState();
}

class _ApuPressableState extends State<ApuPressable> {
  bool _pressed = false;
  bool _hover = false;

  void _press(bool v) {
    if (widget.onTap == null || _pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final border = widget.borderColor ?? context.borderColor;
    final fill = widget.color ??
        (_hover && widget.onTap != null ? context.subtleBg : context.cardColor);
    final down = _pressed ? widget.depth - 1 : 0.0;
    // Rol de botón para lectores de pantalla cuando es tocable.
    return Semantics(
        container: true,
        button: widget.onTap != null,
        child: MouseRegion(
          cursor: widget.onTap == null
              ? MouseCursor.defer
              : SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onTapDown: (_) => _press(true),
            onTapUp: (_) => _press(false),
            onTapCancel: () => _press(false),
            child: Padding(
              padding: EdgeInsets.only(top: down),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 70),
                padding: widget.padding,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(widget.radius),
                  border: Border(
                    top: BorderSide(color: border, width: 2),
                    left: BorderSide(color: border, width: 2),
                    right: BorderSide(color: border, width: 2),
                    bottom: BorderSide(
                        color: border, width: 2 + widget.depth - down),
                  ),
                ),
                child: widget.child,
              ),
            ),
          ),
        ));
  }
}
