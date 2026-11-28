import 'package:duolingo_clone/data/lesson_data.dart';
import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/offline_progress_store.dart';
import 'package:duolingo_clone/widgets/profile_access_gate.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _progress = OfflineProgress(totalXp: 320, completedLessons: 1);

Widget _gate({
  required Future<void> Function() prepare,
  required Future<OfflineProgress?> Function() loadOffline,
}) =>
    MaterialApp(
      home: ProfileAccessGate(
        prepare: prepare,
        onSignOut: () async {},
        homeBuilder: (_) => const Scaffold(body: Text('Inicio con conexión')),
        loadOfflineProgress: loadOffline,
      ),
    );

void main() {
  test('el resumen local se separa por proyecto y cuenta y admite borrado',
      () async {
    SharedPreferences.setMockInitialValues({});
    const store = OfflineProgressStore();
    await store.write('demo', 'a', _progress);
    expect((await store.read('demo', 'a'))?.totalXp, 320);
    expect(await store.read('demo', 'b'), isNull);
    expect(await store.read('other', 'a'), isNull);
    await store.remove('demo', 'a');
    expect(await store.read('demo', 'a'), isNull);
  });

  test('un resumen incompatible no habilita el modo offline', () async {
    SharedPreferences.setMockInitialValues({
      'apuGo.offlineProgress.v1.demo.a':
          '{"totalXp":320,"completedLessons":31}',
    });
    expect(await const OfflineProgressStore().read('demo', 'a'), isNull);
  });

  testWidgets('sin progreso guardado no se ofrece el modo offline',
      (tester) async {
    await tester.pumpWidget(_gate(
      prepare: () async =>
          throw const BackendFailure(BackendFailureKind.network),
      loadOffline: () async => null,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Estudiar sin conexión'), findsNothing);
  });

  testWidgets('un permiso denegado no usa el acceso offline como respaldo',
      (tester) async {
    var lookups = 0;
    await tester.pumpWidget(_gate(
      prepare: () async => throw FirebaseException(
          plugin: 'cloud_firestore', code: 'permission-denied'),
      loadOffline: () async {
        lookups++;
        return _progress;
      },
    ));
    await tester.pumpAndSettle();
    expect(lookups, 0);
    expect(find.text('Estudiar sin conexión'), findsNothing);
  });

  testWidgets(
      'permite practicar sin cambiar el resumen y reintentar al volver la red',
      (tester) async {
    var connected = false;
    await tester.pumpWidget(_gate(
      prepare: () async {
        if (!connected) {
          throw FirebaseException(
              plugin: 'cloud_firestore', code: 'unavailable');
        }
      },
      loadOffline: () async => _progress,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estudiar sin conexión'));
    await tester.pumpAndSettle();
    final summary = find.text('320 XP · 1 lección completada');
    expect(summary, findsOneWidget);
    await tester.tap(find.text('Saludos'));
    await tester.pumpAndSettle();

    var answered = 0;
    for (final question in LessonData.getQuestions(1)) {
      if (question['type'] != 'multiple' && question['type'] != 'fill') {
        continue;
      }
      final correct = question['correct'];
      final options = question['options'];
      if (options is! List || !options.contains(correct)) continue;
      expect(find.text(question['question'] as String), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, correct as String));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continuar'));
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      answered++;
    }
    expect(answered, greaterThan(0));
    expect(
        find.text('Práctica terminada: $answered/$answered'), findsOneWidget);
    await tester.tap(find.text('Volver al catálogo'));
    await tester.pumpAndSettle();
    expect(summary, findsOneWidget);
    connected = true;
    await tester.tap(find.text('Reintentar conexión'));
    await tester.pumpAndSettle();
    expect(find.text('Inicio con conexión'), findsOneWidget);
  });
}
