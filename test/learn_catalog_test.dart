import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:duolingo_clone/models/lesson_catalog.dart';
import 'package:duolingo_clone/models/user_progress.dart';
import 'package:duolingo_clone/screens/learn/learn_screen.dart';
import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/lesson_catalog_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class CatalogStub implements LessonCatalogRepository {
  final Future<LessonCatalog> Function(int) response;
  int calls = 0;

  CatalogStub(this.response);

  @override
  Future<LessonCatalog> load() => response(++calls);
}

void main() {
  final rows = (jsonDecode(
    File('backend/test/fixtures/lesson-catalog.json').readAsStringSync(),
  ) as List)
      .cast<Map<String, dynamic>>();
  final catalog = LessonCatalog.fromRows(rows);
  final updated = LessonCatalog.fromRows([
    rows.first,
    {...rows[1], 'title': 'Titulo remoto', 'subtitle': 'Subtitulo remoto'},
    ...rows.skip(2),
  ]);

  UserProgress progress() => UserProgress(
        uid: 'test-user',
        email: 'test@example.invalid',
        lessonsProgress: {
          1: LessonProgress(isCompleted: true),
          98: LessonProgress(isCompleted: true),
        },
      );

  Widget app(
    LessonCatalogRepository repository,
    Stream<UserProgress?> progressStream, {
    Future<void> Function(int, Color)? onOpenLesson,
  }) =>
      MaterialApp(
        home: LearnScreen(
          catalogRepository: repository,
          progressStream: progressStream,
          onOpenLesson: onOpenLesson,
        ),
      );

  testWidgets('carga una vez y renderiza encabezado y nodos remotos',
      (tester) async {
    final pending = Completer<LessonCatalog>();
    final remote = CatalogStub((_) => pending.future);
    final changes = StreamController<UserProgress?>();
    addTearDown(changes.close);
    await tester.pumpWidget(app(remote, changes.stream));
    expect(find.text('Cargando catálogo...'), findsOneWidget);
    pending.complete(updated);
    changes.add(progress());
    await tester.pumpAndSettle();

    expect(find.text('Titulo remoto'), findsOneWidget);
    expect(find.text('1 de 30 lecciones completadas'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Subtitulo remoto'), 180);
    expect(find.text('Subtitulo remoto'), findsOneWidget);

    changes.add(UserProgress(uid: 'test-user', email: 'test@example.invalid'));
    await tester.pumpAndSettle();
    expect(remote.calls, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('503 permite reintentar sin cambiar de fuente', (tester) async {
    final remote = CatalogStub((call) async {
      if (call == 1) {
        throw const BackendFailure(BackendFailureKind.unavailable);
      }
      return updated;
    });
    await tester.pumpWidget(app(remote, Stream.value(progress())));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo cargar el catálogo'), findsOneWidget);
    expect(find.text('Usando el catálogo local'), findsNothing);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Titulo remoto'), findsOneWidget);
    expect(remote.calls, 2);
  });

  testWidgets('respaldo local se activa solo al pulsar y se indica',
      (tester) async {
    final remote = CatalogStub((_) async {
      throw const BackendFailure(BackendFailureKind.invalidResponse);
    });
    await tester.pumpWidget(app(remote, Stream.value(progress())));
    await tester.pumpAndSettle();
    expect(find.text('Usando el catálogo local'), findsNothing);
    await tester.tap(find.text('Usar catálogo local'));
    await tester.pumpAndSettle();
    expect(find.text('Usando el catálogo local'), findsOneWidget);
    expect(find.text('Familia'), findsOneWidget);
    expect(find.text('1 de 30 lecciones completadas'), findsOneWidget);
    expect(remote.calls, 1);
  });

  for (final mode in ['empaquetado', 'api']) {
    testWidgets('$mode conserva total, siguiente ID y candados',
        (tester) async {
      final opened = <int>[];
      final repository = mode == 'empaquetado'
          ? const BundledLessonCatalogRepository()
          : CatalogStub((_) async => catalog);
      await tester.pumpWidget(app(
        repository,
        Stream.value(progress()),
        onOpenLesson: (id, _) async => opened.add(id),
      ));
      await tester.pumpAndSettle();
      expect(find.text('1 de 30 lecciones completadas'), findsOneWidget);
      expect(find.text('Familia'), findsOneWidget);
      await tester.tap(find.text('Continuar'));
      expect(opened, [2]);

      final locked = find.byKey(const ValueKey('catalog-lesson-3'));
      await tester.scrollUntilVisible(locked, 180);
      expect(tester.widget<GestureDetector>(locked).onTap, isNull);
      final unlocked = find.byKey(const ValueKey('catalog-lesson-2'));
      await tester.ensureVisible(unlocked);
      await tester.pumpAndSettle();
      await tester.tap(unlocked);
      expect(opened, [2, 2]);
    });
  }

  testWidgets('un resultado anterior no reemplaza el reintento vigente',
      (tester) async {
    final older = Completer<LessonCatalog>();
    final latest = Completer<LessonCatalog>();
    final remote = CatalogStub((call) {
      if (call == 1) return Future.error(StateError('detalle privado'));
      return call == 2 ? older.future : latest.future;
    });
    await tester.pumpWidget(app(remote, Stream.value(progress())));
    await tester.pumpAndSettle();
    expect(find.textContaining('detalle privado'), findsNothing);
    final retry = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Reintentar'),
    );
    retry.onPressed!();
    retry.onPressed!();
    await tester.pump();
    latest.complete(updated);
    await tester.pumpAndSettle();
    older.complete(catalog);
    await tester.pumpAndSettle();
    expect(find.text('Titulo remoto'), findsOneWidget);
    expect(find.text('Familia'), findsNothing);
  });

  testWidgets('no usa el resultado tras desmontar Aprender', (tester) async {
    final pending = Completer<LessonCatalog>();
    await tester.pumpWidget(app(
      CatalogStub((_) => pending.future),
      const Stream.empty(),
    ));
    await tester.pumpWidget(const SizedBox());
    pending.complete(catalog);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
