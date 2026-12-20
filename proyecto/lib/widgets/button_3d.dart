import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';

/// Botón principal de APUGO al estilo de los cursos gamificados: relleno
/// sólido, texto en mayúsculas y un borde inferior "táctil" de 4 px que se
/// hunde por completo al presionar.
///
/// Con [outlined] se dibuja la variante secundaria: fondo de tarjeta, borde de
/// 2 px y texto en el color de acción.
class Button3D extends StatefulWidget {
  final String text;
  final Color color;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final bool outlined;

  const Button3D({
    super.key,
    required this.text,
    required this.color,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.outlined = false,
  });

  /// Variante secundaria (contorno de 2 px).
  const Button3D.outlined({
    super.key,
    required this.text,
    this.color = AppColors.primary,
    this.onPressed,
    this.isLoading = false,
    this.icon,
  }) : outlined = true;

  /// Color del borde inferior de un relleno dado.
  static Color depthOf(Color color) => color == AppColors.primary
      ? AppColors.primaryDark
      : Color.lerp(color, Colors.black, 0.28)!;

  @override
  State<Button3D> createState() => _Button3DState();
}

class _Button3DState extends State<Button3D> {
  static const double _depth = 4;
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onPressed == null || _pressed == value) return;
    if (value) HapticFeedback.lightImpact();
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final isDisabled = widget.onPressed == null && !widget.isLoading;
    final Color fill;
    final Color depth;
    final Color foreground;
    Border? border;
    if (isDisabled) {
      fill = context.isDark
          ? AppColors.darkSurfaceHigh
          : AppColors.lightSurfaceHigh;
      depth = fill;
      foreground = context.textSecondary;
    } else if (widget.outlined) {
      fill = context.cardColor;
      depth = context.borderColor;
      foreground = context.isDark ? AppColors.darkPrimary : widget.color;
      border = Border.all(color: context.borderColor, width: 2);
    } else {
      fill = widget.color;
      depth = Button3D.depthOf(widget.color);
      foreground = Colors.white;
    }
    final down = _pressed ? _depth : 0.0;

    return Semantics(
      button: true,
      enabled: !isDisabled,
      child: MouseRegion(
        cursor: isDisabled ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onPressed,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          child: Padding(
            padding: EdgeInsets.only(top: down, bottom: _depth - down),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 70),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 18),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: border,
                boxShadow: [
                  BoxShadow(
                    color: depth,
                    offset: Offset(0, _depth - down),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: widget.isLoading
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          color: foreground, strokeWidth: 3),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(widget.icon, color: foreground, size: 20),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            widget.text.toUpperCase(),
                            semanticsLabel: widget.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.button.copyWith(color: foreground),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
