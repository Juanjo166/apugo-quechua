import 'package:flutter/material.dart';

/// Un tramo de texto y si va en negrita.
typedef MarkdownSpan = ({String text, bool bold});

/// Texto con **negrita** de markdown resuelta, para las respuestas del tutor.
///
/// Solo entiende `**negrita**`. Ni cursiva, ni listas, ni títulos, ni bloques
/// de código: `api/_prompt.js` le pide a Groq que no use nada más, así que el
/// cliente solo tiene que cubrir lo que el servidor permite. Cualquier otro
/// markdown que se cuele se muestra literal, que es feo pero legible.
///
/// Es a propósito un widget propio en vez de una dependencia: `flutter_markdown`
/// está descontinuado y arrastrar un renderer completo por un único elemento de
/// formato no compensa.
class MarkdownText extends StatelessWidget {
  /// Texto crudo, tal como llegó del modelo.
  final String data;

  /// Estilo base. Los tramos en negrita solo le añaden el peso, así que el
  /// color y la altura de línea salen de aquí y el widget funciona igual en
  /// claro y en oscuro sin saber nada del tema.
  final TextStyle? style;

  const MarkdownText(this.data, {super.key, this.style});

  /// Sin `dotAll`: `.` no cruza saltos de línea a propósito.
  ///
  /// Si el modelo abre un `**` y no lo cierra, el marcador huérfano solo puede
  /// emparejarse con otro de su misma línea. Con `dotAll` se emparejaría con
  /// uno tres líneas más abajo y pondría en negrita medio mensaje.
  ///
  /// El `+?` es no codicioso —`**a** y **b**` son dos tramos, no uno— y exige
  /// al menos un carácter, así que `****` no es negrita vacía: es texto.
  static final RegExp _boldPattern = RegExp(r'\*\*(.+?)\*\*');

  /// Divide el texto en tramos, marcando los envueltos en `**`.
  ///
  /// Función pura: mismo texto, mismos tramos. Concatenar los `text` devuelve
  /// siempre el texto visible, sin los marcadores.
  ///
  /// Los asteriscos que no forman un par —`Usa **allin` a medias, o el `*` de
  /// `3 * 4 = 12`— no casan con el patrón y sobreviven dentro de un tramo
  /// normal, que es justo lo que hay que enseñar.
  static List<MarkdownSpan> parseBold(String source) {
    final spans = <MarkdownSpan>[];
    var cursor = 0;

    for (final match in _boldPattern.allMatches(source)) {
      if (match.start > cursor) {
        spans.add((text: source.substring(cursor, match.start), bold: false));
      }
      spans.add((text: match.group(1)!, bold: true));
      cursor = match.end;
    }

    if (cursor < source.length) {
      spans.add((text: source.substring(cursor), bold: false));
    }

    // Un texto vacío no debe devolver una lista vacía: quien la consuma espera
    // al menos un tramo.
    if (spans.isEmpty) {
      spans.add((text: source, bold: false));
    }

    return spans;
  }

  @override
  Widget build(BuildContext context) {
    // SelectableText, no Text: la respuesta del tutor se puede copiar y eso no
    // se pierde al pasar a texto enriquecido.
    return SelectableText.rich(
      TextSpan(
        children: [
          for (final span in parseBold(data))
            TextSpan(
              text: span.text,
              style: span.bold
                  ? const TextStyle(fontWeight: FontWeight.bold)
                  : null,
            ),
        ],
      ),
      style: style,
    );
  }
}
