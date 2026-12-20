import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';
import '../services/pronunciation_service.dart';
import 'apugo_ui.dart';
import 'button_3d.dart';

/// Piezas visuales compartidas por las sesiones de práctica (repaso general,
/// errores): mismo lenguaje que las lecciones — barra gruesa, opciones con
/// tecla numerada, fichas con relieve y panel inferior de resultado.

/// Barra superior: cerrar, barra de avance gruesa y un contador a la derecha.
class ExerciseTopBar extends StatelessWidget implements PreferredSizeWidget {
  const ExerciseTopBar({
    super.key,
    required this.progress,
    required this.onClose,
    required this.trailing,
    this.color = AppColors.brand,
  });

  final double progress;
  final VoidCallback onClose;
  final Widget trailing;
  final Color color;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 64,
      backgroundColor: context.scaffoldBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleSpacing: 0,
      leading: IconButton(
        tooltip: 'Salir',
        icon: Icon(Icons.close_rounded, color: context.iconDefault, size: 28),
        onPressed: onClose,
      ),
      title: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: progress.clamp(0.0, 1.0)),
            duration: AppMotion.progressFill,
            curve: AppMotion.progressCurve,
            builder: (context, v, _) =>
                ExerciseProgressBar(value: v, color: color),
          ),
        ),
      ),
      actions: [
        Padding(padding: const EdgeInsets.only(right: 16), child: trailing),
      ],
    );
  }
}

/// Contador "ícono + número" sin fondo, como los de la barra de estadísticas.
class ExerciseCounter extends StatelessWidget {
  const ExerciseCounter(
      {super.key,
      required this.icon,
      required this.value,
      required this.color});

  final IconData icon;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: color, size: 26),
      const SizedBox(width: 4),
      Text(value,
          style: AppFonts.button
              .copyWith(fontSize: 18, letterSpacing: 0, color: color)),
    ]);
  }
}

/// Barra de avance gruesa con un reflejo claro sobre el relleno.
class ExerciseProgressBar extends StatelessWidget {
  const ExerciseProgressBar(
      {super.key, required this.value, this.color = AppColors.brand});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 16,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth * value;
        return Stack(children: [
          Container(
            decoration: BoxDecoration(
              color: context.isDark
                  ? AppColors.darkSurfaceHighest
                  : AppColors.lightSurfaceHighest,
              borderRadius: BorderRadius.circular(AppRadii.full),
            ),
          ),
          if (w > 0)
            Container(
              width: w.clamp(16.0, c.maxWidth),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(AppRadii.full),
              ),
              padding: const EdgeInsets.fromLTRB(8, 3, 8, 0),
              alignment: Alignment.topCenter,
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
              ),
            ),
        ]);
      }),
    );
  }
}

/// Etiqueta de contexto sobre el enunciado (lección de origen, fallos…).
class ExerciseTag extends StatelessWidget {
  const ExerciseTag(
      {super.key,
      required this.icon,
      required this.label,
      required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fg = context.isDark ? Color.lerp(color, Colors.white, 0.3)! : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.18 : 0.1),
        borderRadius: BorderRadius.circular(AppRadii.base),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: fg),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label.toUpperCase(),
              semanticsLabel: label,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.caps.copyWith(fontSize: 12, color: fg)),
        ),
      ]),
    );
  }
}

/// Encabezado del ejercicio: rótulo en mayúsculas y enunciado.
class ExerciseHeading extends StatelessWidget {
  const ExerciseHeading(
      {super.key, required this.kicker, required this.question, this.image});

  final String kicker;
  final String question;
  final String? image;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ApuCapsLabel(kicker,
            color: context.isDark ? AppColors.darkPrimary : AppColors.primary),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text(question,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (image != null) ...[
            const SizedBox(width: 12),
            Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(AppRadii.lg),
                border: Border(
                  top: BorderSide(color: context.borderColor, width: 2),
                  left: BorderSide(color: context.borderColor, width: 2),
                  right: BorderSide(color: context.borderColor, width: 2),
                  bottom: BorderSide(color: context.borderColor, width: 5),
                ),
              ),
              child: Text(image!, style: const TextStyle(fontSize: 40)),
            ),
          ],
        ]),
      ],
    );
  }
}

/// Estado visual de una opción.
enum OptionState { idle, selected, correct, wrong }

/// Opción con tecla numerada y botón de escuchar.
class ExerciseOption extends StatelessWidget {
  const ExerciseOption({
    super.key,
    required this.text,
    required this.number,
    required this.state,
    this.onTap,
  });

  final String text;
  final int number;
  final OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    Color? fill;
    Color border = context.borderColor;
    Color fg = context.textPrimary;
    switch (state) {
      case OptionState.correct:
        fill = dark
            ? AppColors.success.withValues(alpha: 0.18)
            : AppColors.successLight;
        border = AppColors.success;
        fg = dark ? const Color(0xFF86EFAC) : AppColors.success;
      case OptionState.wrong:
        fill = dark
            ? AppColors.error.withValues(alpha: 0.18)
            : AppColors.errorLight;
        border = AppColors.error;
        fg = dark ? const Color(0xFFFFB4AB) : AppColors.error;
      case OptionState.selected:
        fill = context.selectedBg;
        border = dark ? AppColors.darkPrimary : AppColors.brand;
        fg = context.primaryAction;
      case OptionState.idle:
        break;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ApuPressable(
        color: fill,
        borderColor: border,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Row(children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: border, width: 2),
            ),
            child: ExcludeSemantics(
                child: Text('$number',
                    style: AppFonts.caps.copyWith(
                        color: state == OptionState.idle
                            ? context.textSecondary
                            : fg))),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: fg, fontWeight: FontWeight.w700)),
          ),
          if (state == OptionState.correct)
            const Icon(Icons.check_circle_rounded, color: AppColors.success)
          else if (state == OptionState.wrong)
            const Icon(Icons.cancel_rounded, color: AppColors.error)
          else
            IconButton(
              tooltip: 'Escuchar',
              visualDensity: VisualDensity.compact,
              onPressed: () => PronunciationService().speak(text),
              icon: Icon(Icons.volume_up_rounded,
                  color: context.primaryAction, size: 22),
            ),
        ]),
      ),
    );
  }
}

/// Opción de dos líneas (quechua y traducción) con tecla numerada.
class ExerciseChoiceCard extends StatelessWidget {
  const ExerciseChoiceCard({
    super.key,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.titleStyle,
    this.subtitleStyle,
  });

  final int number;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;

  @override
  Widget build(BuildContext context) {
    return ApuPressable(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Row(children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.borderColor, width: 2),
          ),
          child: ExcludeSemantics(
              child: Text('$number',
                  style: AppFonts.caps.copyWith(color: context.textSecondary))),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: titleStyle),
              const SizedBox(height: 2),
              Text(subtitle, style: subtitleStyle),
            ],
          ),
        ),
      ]),
    );
  }
}

/// Ejercicio de ordenar: zona de respuesta entre líneas y banco de fichas.
class ExerciseSentenceBuilder extends StatelessWidget {
  const ExerciseSentenceBuilder({
    super.key,
    required this.selected,
    required this.available,
    required this.locked,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> selected;
  final List<String> available;
  final bool locked;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;

  Widget _chip(BuildContext context, String word, bool chosen,
          VoidCallback? onTap) =>
      ApuPressable(
        onTap: onTap,
        radius: AppRadii.base,
        depth: 3,
        color: chosen ? context.selectedBg : null,
        borderColor: chosen
            ? (context.isDark ? AppColors.darkPrimary : AppColors.brand)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Text(word,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: chosen ? context.primaryAction : context.textPrimary)),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: context.borderColor, width: 2),
              bottom: BorderSide(color: context.borderColor, width: 2),
            ),
          ),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final w in selected)
                _chip(context, w, true, locked ? null : () => onRemove(w)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final w in available)
              _chip(context, w, false, locked ? null : () => onAdd(w)),
          ],
        ),
      ],
    );
  }
}

/// Panel inferior: botón COMPROBAR y, tras responder, franja de resultado.
class ExerciseFeedbackPanel extends StatelessWidget {
  const ExerciseFeedbackPanel({
    super.key,
    required this.showResult,
    required this.isCorrect,
    required this.correctAnswer,
    required this.canCheck,
    required this.onCheck,
    required this.onContinue,
    this.continueText = 'Continuar',
    this.checkColor = AppColors.primary,
  });

  final bool showResult;
  final bool isCorrect;
  final String correctAnswer;
  final bool canCheck;
  final VoidCallback onCheck;
  final VoidCallback onContinue;
  final String continueText;
  final Color checkColor;

  @override
  Widget build(BuildContext context) {
    final tone = isCorrect ? AppColors.success : AppColors.error;
    final toneText = context.isDark
        ? (isCorrect ? const Color(0xFF86EFAC) : const Color(0xFFFFB4AB))
        : tone;
    final text = Theme.of(context).textTheme;

    return AnimatedContainer(
      duration: AppMotion.surfaceEnter,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: showResult
            ? (context.isDark
                ? tone.withValues(alpha: 0.16)
                : (isCorrect ? AppColors.successLight : AppColors.errorLight))
            : context.scaffoldBg,
        border: Border(
          top: BorderSide(
              color: showResult ? Colors.transparent : context.dividerClr,
              width: 2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (showResult) ...[
                Row(children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: context.isDark ? context.cardColor : Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                        isCorrect ? Icons.check_rounded : Icons.close_rounded,
                        color: tone,
                        size: 42),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(isCorrect ? '¡Excelente!' : 'Solución correcta:',
                            style: text.headlineSmall?.copyWith(
                                color: toneText, fontWeight: FontWeight.w700)),
                        if (!isCorrect)
                          Text(correctAnswer,
                              style:
                                  text.titleMedium?.copyWith(color: toneText)),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
              ],
              SizedBox(
                width: double.infinity,
                child: Button3D(
                  text: showResult ? continueText : 'Comprobar',
                  color: showResult ? tone : checkColor,
                  onPressed:
                      showResult ? onContinue : (canCheck ? onCheck : null),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Dato de la pantalla final: tarjeta con borde de color y su ícono.
class ResultStat {
  const ResultStat(this.icon, this.value, this.label, this.color);
  final IconData icon;
  final String value;
  final String label;
  final Color color;
}

/// Pantalla de cierre de una práctica: medalla, título y tarjetas de datos.
class ExerciseResultView extends StatelessWidget {
  const ExerciseResultView({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.stats,
    required this.primaryText,
    required this.onPrimary,
    this.secondaryText,
    this.onSecondary,
    this.extra = const [],
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final List<ResultStat> stats;
  final String primaryText;
  final VoidCallback? onPrimary;
  final String? secondaryText;
  final VoidCallback? onSecondary;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            // En teléfonos bajos o con letra grande se desplaza; si cabe,
            // los Spacer mantienen el contenido centrado y el botón abajo.
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Spacer(),
                          // Medalla con relieve.
                          Container(
                            width: 128,
                            height: 128,
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color.lerp(color, Colors.white, 0.25)!,
                                  color
                                ],
                              ),
                              border: Border.all(color: Colors.white, width: 5),
                              boxShadow: [
                                BoxShadow(
                                    color: AppColors.depth(color),
                                    offset: const Offset(0, 8)),
                              ],
                            ),
                            child: Icon(icon, color: Colors.white, size: 64),
                          ),
                          const SizedBox(height: 24),
                          Text(title,
                              textAlign: TextAlign.center,
                              style: text.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: context.isDark
                                      ? Color.lerp(color, Colors.white, 0.3)
                                      : AppColors.depth(color))),
                          const SizedBox(height: 6),
                          Text(subtitle,
                              textAlign: TextAlign.center,
                              style: text.bodyLarge),
                          const SizedBox(height: 28),
                          Row(children: [
                            for (var i = 0; i < stats.length; i++) ...[
                              if (i > 0) const SizedBox(width: 12),
                              Expanded(child: ResultStatCard(stat: stats[i])),
                            ],
                          ]),
                          ...extra,
                          const Spacer(),
                          SizedBox(
                            width: double.infinity,
                            child: Button3D(
                                text: primaryText,
                                color: AppColors.primary,
                                onPressed: onPrimary),
                          ),
                          if (secondaryText != null) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: Button3D.outlined(
                                  text: secondaryText!, onPressed: onSecondary),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de un dato final: cabecera de color y valor sobre la superficie.
class ResultStatCard extends StatelessWidget {
  const ResultStatCard({super.key, required this.stat});

  final ResultStat stat;

  @override
  Widget build(BuildContext context) {
    final s = stat;

    return Container(
      decoration: BoxDecoration(
        color: s.color,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: s.color, width: 2),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(s.label.toUpperCase(),
                semanticsLabel: s.label,
                maxLines: 1,
                style:
                    AppFonts.caps.copyWith(fontSize: 11, color: Colors.white)),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(AppRadii.md - 2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(s.icon, color: s.color, size: 22),
            const SizedBox(width: 6),
            Flexible(
                child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(s.value,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.isDark
                          ? Color.lerp(s.color, Colors.white, 0.3)
                          : s.color)),
            )),
          ]),
        ),
      ]),
    );
  }
}

/// Confirmación para salir de una sesión sin perder el avance por accidente.
/// Devuelve `true` si el usuario decide salir.
Future<bool> confirmExerciseExit(
  BuildContext context, {
  String title = '¿Seguro que quieres salir?',
  String message = 'Perderás el avance de esta sesión.',
}) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.sentiment_dissatisfied_rounded,
                    color: AppColors.error, size: 40),
              ),
              const SizedBox(height: 16),
              Text(title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: Button3D(
                  text: 'Seguir practicando',
                  color: AppColors.primary,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: Button3D.outlined(
                  text: 'Salir',
                  color: AppColors.error,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return leave ?? false;
}

/// Protege una sesión del botón/gesto "atrás" de Android: en lugar de salir
/// de golpe, pide la misma confirmación que la X de la barra superior.
class ExerciseExitGuard extends StatelessWidget {
  const ExerciseExitGuard({
    super.key,
    required this.child,
    this.enabled = true,
    this.title = '¿Seguro que quieres salir?',
    this.message = 'Perderás el avance de esta sesión.',
  });

  final Widget child;
  final bool enabled;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !enabled,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await confirmExerciseExit(context,
            title: title, message: message)) {
          navigator.pop();
        }
      },
      child: child,
    );
  }
}
