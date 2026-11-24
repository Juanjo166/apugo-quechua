import 'package:duolingo_clone/widgets/markdown_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Concatena los tramos: debe devolver el texto ya sin los marcadores.
String visible(List<MarkdownSpan> spans) => spans.map((s) => s.text).join();

/// Solo los tramos que van en negrita, en orden.
List<String> boldParts(List<MarkdownSpan> spans) =>
    spans.where((s) => s.bold).map((s) => s.text).toList();

void main() {
  group('MarkdownText.parseBold', () {
    test('el caso normal: una negrita en medio de la frase', () {
      final spans = MarkdownText.parseBold('Hola, **allin** significa bien');

      expect(boldParts(spans), ['allin']);
      expect(visible(spans), 'Hola, allin significa bien');
    });

    test('un texto sin marcadores da un unico tramo normal', () {
      final spans = MarkdownText.parseBold('Napaykullayki quiere decir hola');

      expect(spans.length, 1);
      expect(spans.first.bold, isFalse);
      expect(spans.first.text, 'Napaykullayki quiere decir hola');
    });

    test('varias negritas se separan en tramos distintos', () {
      final spans = MarkdownText.parseBold('**wasi** es casa y **misi** gato');

      expect(boldParts(spans), ['wasi', 'misi']);
      expect(visible(spans), 'wasi es casa y misi gato');
    });

    test('un ** sin cerrar se muestra literal', () {
      const source = 'Usa **allin cuando saludes';
      final spans = MarkdownText.parseBold(source);

      expect(boldParts(spans), isEmpty);
      expect(visible(spans), source, reason: 'los asteriscos siguen a la vista');
    });

    test('un asterisco suelto no abre negrita', () {
      const source = '3 * 4 = 12 y 5 * 2 = 10';
      final spans = MarkdownText.parseBold(source);

      expect(boldParts(spans), isEmpty);
      expect(visible(spans), source);
    });

    test('**** no es una negrita vacia', () {
      final spans = MarkdownText.parseBold('****');

      expect(boldParts(spans), isEmpty);
      expect(visible(spans), '****');
    });

    test('un ** huerfano no arrastra las lineas siguientes', () {
      // El regex va sin dotAll justo por esto: si `.` cruzara los saltos de
      // linea, este texto saldria con "abierta ... otra" todo en negrita.
      const source = 'Primera **abierta\nsegunda linea\ntercera **otra';
      final spans = MarkdownText.parseBold(source);

      expect(boldParts(spans), isEmpty);
      expect(visible(spans), source);
    });

    test('la negrita si funciona dentro de un texto multilinea', () {
      final spans = MarkdownText.parseBold('Uno **dos**\ntres **cuatro**');

      expect(boldParts(spans), ['dos', 'cuatro']);
      expect(visible(spans), 'Uno dos\ntres cuatro');
    });

    test('las negritas mal anidadas no rompen ni dejan asteriscos sueltos', () {
      final spans = MarkdownText.parseBold('**a **b** c**');

      expect(visible(spans), isNot(contains('*')));
      expect(visible(spans).replaceAll(' ', ''), 'abc');
    });

    test('un texto vacio devuelve un tramo vacio, no una lista vacia', () {
      final spans = MarkdownText.parseBold('');

      expect(spans.length, 1);
      expect(spans.first.text, isEmpty);
      expect(spans.first.bold, isFalse);
    });

    test('conserva acentos, enes y signos de apertura', () {
      final spans =
          MarkdownText.parseBold('**ñawi** significa "ojo", ¿lo recuerdas?');

      expect(boldParts(spans), ['ñawi']);
      expect(visible(spans), 'ñawi significa "ojo", ¿lo recuerdas?');
    });

    test('es determinista', () {
      const source = 'Di **allillanchu** y luego **allinmi**';
      final first = MarkdownText.parseBold(source);

      for (var i = 0; i < 50; i++) {
        final again = MarkdownText.parseBold(source);
        expect(again.length, first.length);
        expect(visible(again), visible(first));
        expect(boldParts(again), boldParts(first));
      }
    });
  });

  group('MarkdownText widget', () {
    testWidgets('pinta la negrita y deja el resto con el estilo base',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MarkdownText(
              'Hola, **allin** significa bien',
              style: TextStyle(color: Colors.black, height: 1.35),
            ),
          ),
        ),
      );

      final widget = tester.widget<SelectableText>(find.byType(SelectableText));
      final children = widget.textSpan!.children!.cast<TextSpan>();

      expect(children.map((s) => s.text).join(), 'Hola, allin significa bien');

      final bold = children.firstWhere((s) => s.text == 'allin');
      expect(bold.style?.fontWeight, FontWeight.bold);

      // Los tramos normales no declaran estilo: heredan el base, y con el el
      // color del tema. Por eso el widget funciona en claro y en oscuro.
      final plain = children.firstWhere((s) => s.text == 'Hola, ');
      expect(plain.style, isNull);
      expect(widget.style?.height, 1.35);
    });

    testWidgets('sigue siendo seleccionable', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: MarkdownText('**allin**')),
        ),
      );

      expect(find.byType(SelectableText), findsOneWidget);
    });
  });
}
