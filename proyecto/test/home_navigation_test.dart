import 'package:duolingo_clone/screens/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _app = MaterialApp(
  home: HomeScreen(
    pages: [
      Center(child: Text('Pagina 0')),
      Center(child: Text('Pagina 1')),
      Center(child: Text('Pagina 2')),
      Center(child: Text('Pagina 3')),
    ],
  ),
);

void main() {
  testWidgets('la barra lateral cambia de pagina sin PageView en escritorio', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app);

    expect(find.text('Pagina 0'), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
    await tester.tap(find.text('PERFIL'));
    await tester.pumpAndSettle();
    expect(find.text('Pagina 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la pagina sigue seleccionada al pasar de escritorio a movil', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app);
    await tester.tap(find.text('PERFIL'));
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsOneWidget);
    expect(find.text('Pagina 3').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Practicar'));
    await tester.pumpAndSettle();
    expect(find.text('Pagina 1').hitTestable(), findsOneWidget);

    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(find.text('Pagina 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
