import 'package:duolingo_clone/widgets/loading_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('EmptyState muestra el contenido principal y la accion',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyState(
            title: 'Sin participantes',
            subtitle: 'Completa una leccion para aparecer aqui.',
            icon: Icons.emoji_events_outlined,
            action: ElevatedButton(
              onPressed: () {},
              child: const Text('Reintentar'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Sin participantes'), findsOneWidget);
    expect(
        find.text('Completa una leccion para aparecer aqui.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events_outlined), findsOneWidget);
  });

  testWidgets('ErrorState renderiza el mensaje y el boton de reintento',
      (tester) async {
    var retried = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorState(
            message: 'No se pudo cargar el progreso.',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('No se pudo cargar el progreso.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pump();

    expect(retried, isTrue);
  });
}
