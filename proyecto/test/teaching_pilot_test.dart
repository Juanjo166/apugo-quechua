import 'dart:async';

import 'package:duolingo_clone/screens/teaching_pilot/teaching_pilot_app.dart';
import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/backend/session_token_provider.dart';
import 'package:duolingo_clone/services/backend/teaching_pilot_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const owner = BackendSession('owner', 1);
const peer = BackendSession('peer', 2);

class _Tokens implements SessionTokenProvider {
  BackendSession current = owner;
  @override
  BackendSession captureSession() => current;
  @override
  bool isCurrent(BackendSession session) => identical(session, current);
  @override
  Future<String> getIdToken(BackendSession session,
          {required bool forceRefresh}) async =>
      forceRefresh ? 'renewed' : 'demo';
}

class _Access implements TeachingAccess {
  final changes = StreamController<BackendSession?>();
  final Future<PilotJson> Function(BackendSession, String, String, PilotJson?)
      handler;
  _Access(this.handler);
  @override
  Stream<BackendSession?> get sessions => changes.stream;
  @override
  Future<String> role(BackendSession session) async => session.uid == 'owner'
      ? 'teacher'
      : session.uid == 'admin'
          ? 'admin'
          : 'student';
  @override
  Future<PilotJson> request(BackendSession session, String path,
          {String method = 'GET', PilotJson? body, String? cursor}) =>
      handler(session, path, method, body);
  @override
  Future<void> signIn(String account, String password) async {}
  @override
  Future<void> signOut() async => changes.add(null);
  @override
  Future<void> dispose() => changes.close();
}

PilotJson page(List<PilotJson> rows) => {'data': rows, 'nextCursor': null};

Future<void> tap(WidgetTester tester, String text, {bool settle = true}) async {
  final finder = find.text(text).last;
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }
}

Future<void> _mount(
    WidgetTester tester, _Access access, BackendSession session) async {
  await tester.pumpWidget(TeachingPilotApp(access: access));
  access.changes.add(session);
  await tester.pump();
  await tester.pump();
}

void main() {
  test('configuracion del piloto exige debug y origen local exacto', () {
    bool enabled(
            {bool debug = true,
            bool rewards = false,
            String origin = 'http://127.0.0.1:8081'}) =>
        resolveTeachingPilot(
            flag: 'true',
            debug: debug,
            web: true,
            android: false,
            api: 'http://127.0.0.1:3002',
            origin: origin,
            rewards: rewards);
    expect(enabled(), true);
    expect(() => enabled(debug: false), throwsStateError);
    expect(() => enabled(rewards: true), throwsStateError);
    expect(() => enabled(origin: 'http://localhost:8081'), throwsStateError);
  });

  test('API usa ruta local, refresca 401 y descarta respuesta de otra sesion',
      () async {
    final tokens = _Tokens();
    final waiting = Completer<http.Response>();
    final arrived = Completer<void>();
    var calls = 0;
    final api = TeachingPilotApi('http://127.0.0.1:3002', tokens,
        clientFactory: () => MockClient((req) async {
              expect(req.followRedirects, false);
              if (++calls <= 2) {
                expect(req.url.toString(), 'http://127.0.0.1:3002/api/v1/me');
                expect(req.headers['authorization'],
                    calls == 1 ? 'Bearer demo' : 'Bearer renewed');
                return calls == 1
                    ? http.Response('', 401)
                    : http.Response('{"data":{"role":"teacher"}}', 200);
              }
              expect(req.url.path, '/api/v1/teaching-pilot/teacher/content');
              expect(req.url.queryParameters, {'cursor': 'abc'});
              arrived.complete();
              return waiting.future;
            }));
    expect(await api.role(owner), 'teacher');
    final pending = api.request(owner, '/teacher/content', cursor: 'abc');
    final check = expectLater(
        pending,
        throwsA(isA<BackendFailure>()
            .having((e) => e.kind, 'kind', BackendFailureKind.sessionChanged)));
    await arrived.future;
    tokens.current = peer;
    waiting.complete(http.Response('{"data":[]}', 200));
    await check;
    await expectLater(
        api.request(peer, '/teacher/../me'), throwsA(isA<BackendFailure>()));
    expect(calls, 3);
  });

  testWidgets(
      'docente abre reportes y la cuenta siguiente no recibe datos tardios',
      (tester) async {
    final delayed = Completer<PilotJson>();
    final access = _Access((session, path, method, body) async {
      if (path == '/teacher/content') return page([]);
      if (path == '/teacher/groups') {
        return page([
          {'id': 'group-a', 'name': 'Grupo A'}
        ]);
      }
      if (path.endsWith('/report')) return delayed.future;
      expect(path, '/student/assignments');
      expect(session, peer);
      return page([]);
    });
    await _mount(tester, access, owner);
    await tester.pumpAndSettle();
    await tap(tester, 'Mis grupos');
    await tester.tap(find.text('Grupo A'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    access.changes.add(peer);
    await tester.pumpAndSettle();
    delayed.complete(page([
      {'studentId': 'privado', 'lessons': [], 'evaluations': []}
    ]));
    await tester.pumpAndSettle();
    expect(find.text('Mis evaluaciones'), findsOneWidget);
    expect(find.text('Sin registros'), findsOneWidget);
    expect(find.textContaining('privado'), findsNothing);
    expect(find.text('Mis grupos'), findsNothing);
  });

  testWidgets('administrador guarda una cuenta y puede consultar auditoria',
      (tester) async {
    PilotJson? sent;
    final access = _Access((session, path, method, body) async {
      if (method == 'PATCH') {
        expect(path, '/admin/accounts/id-a');
        sent = body;
        return {'data': {}};
      }
      if (path == '/admin/accounts') {
        return page([
          {'id': 'id-a', 'role': 'student', 'status': 'active', 'version': 1}
        ]);
      }
      expect(path, '/admin/audit');
      return page([
        {
          'id': 'audit-a',
          'action': 'account.updated',
          'occurredAt': '2026-11-13',
          'actorId': 'id-admin',
          'resourceId': 'id-a',
          'changes': []
        }
      ]);
    });
    await _mount(tester, access, const BackendSession('admin', 3));
    await tester.pumpAndSettle();
    await tap(tester, 'student · active');
    await tap(tester, 'Guardar cuenta');
    expect(sent, {'version': 1, 'role': 'student', 'status': 'active'});
    expect(find.text('Cambio confirmado por el servidor.'), findsOneWidget);
    await tap(tester, 'Auditoría');
    expect(find.text('account.updated'), findsOneWidget);
    expect(find.text('Nuevo contenido'), findsNothing);
  });

  testWidgets(
      'estudiante reintenta sin perder respuestas y muestra recibo del servidor',
      (tester) async {
    var attempts = 0;
    final assignment = {
      'id': 'a-1',
      'title': 'Evaluación demo',
      'questions': [
        {
          'id': 'q-1',
          'prompt': 'Pregunta demo',
          'options': [
            {'id': 'o-1', 'text': 'Opción A'}
          ]
        },
      ]
    };
    final access = _Access((session, path, method, body) async {
      if (path == '/student/assignments') return page([assignment]);
      if (path == '/student/assignments/a-1') return {'data': assignment};
      expect(path, '/student/assignments/a-1/submission');
      if (method == 'GET') throw const PilotHttpError(404);
      expect(body, {
        'answers': [
          {'questionId': 'q-1', 'optionId': 'o-1'}
        ]
      });
      if (++attempts == 1) throw const PilotHttpError(503);
      return {
        'data': {'correct': 1, 'total': 1}
      };
    });
    await _mount(tester, access, peer);
    await tester.pumpAndSettle();
    await tap(tester, 'Evaluación demo');
    await tap(tester, 'Opción A');
    await tap(tester, 'Entregar evaluación');
    expect(find.text('No pudimos completar la solicitud. Intenta nuevamente.'),
        findsOneWidget);
    await tap(tester, 'Entregar evaluación');
    expect(find.text('Resultado: 1/1'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('docente guarda y publica un borrador de leccion',
      (tester) async {
    PilotJson? content;
    final access = _Access((session, path, method, body) async {
      if (method == 'GET') {
        expect(path, '/teacher/content');
        return page([if (content != null) content!]);
      }
      if (path == '/teacher/content') {
        expect(body, {
          'version': 0,
          'kind': 'lesson',
          'title': 'Lección piloto',
          'position': 0,
          'elements': [
            {'kind': 'text', 'value': 'Lectura de prueba'}
          ],
        });
        content = {
          ...body!,
          'id': 'content-a',
          'version': 1,
          'archived': false,
          'publishedRevisionId': null
        };
      } else {
        expect(path, '/teacher/content/content-a/state');
        expect(body, {'version': 1, 'action': 'publish'});
        content = {...content!, 'version': 2, 'publishedRevisionId': 'rev-a'};
      }
      return {'data': content};
    });
    await _mount(tester, access, owner);
    await tester.pumpAndSettle();
    await tap(tester, 'Nuevo contenido');
    await tester.enterText(find.byType(TextField).first, 'Lección piloto');
    await tap(tester, 'Agregar texto');
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'Lectura de prueba');
    await tap(tester, 'Aplicar');
    await tap(tester, 'Guardar borrador');
    await tap(tester, 'Lección piloto');
    await tap(tester, 'Publicar', settle: false);
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Orden 0 · Versión 2'), findsOneWidget);
  });

  testWidgets('docente agrega una pregunta con la primera opcion correcta',
      (tester) async {
    final access = _Access((session, path, method, body) async {
      expect(path, '/teacher/content');
      return page([]);
    });
    await _mount(tester, access, owner);
    await tap(tester, 'Nuevo contenido');
    await tap(tester, 'Agregar pregunta');

    expect(tester.takeException(), isNull);
    final dialog = find.byType(AlertDialog);
    final fields =
        find.descendant(of: dialog, matching: find.byType(TextField));
    // Enunciado, imagen opcional (SDD-012) y dos opciones.
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(0), 'Selecciona A');
    await tester.enterText(fields.at(2), 'A');
    await tester.enterText(fields.at(3), 'B');
    await tap(tester, 'Aplicar');

    expect(dialog, findsNothing);
    expect(find.text('Selecciona A'), findsOneWidget);
  });

  testWidgets(
      'agregar pregunta a una evaluacion nueva no choca con la respuesta correcta',
      (tester) async {
    final access = _Access((_, path, method, body) async => page([]));
    await _mount(tester, access, owner);
    await tester.pumpAndSettle();
    await tap(tester, 'Nuevo contenido');
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evaluación').last);
    await tester.pumpAndSettle();
    await tap(tester, 'Agregar pregunta');
    expect(tester.takeException(), isNull);
    expect(find.text('Pregunta'), findsOneWidget);
    expect(find.text('Respuesta correcta'), findsOneWidget);
  });

  testWidgets('cambiar de cuenta elimina el dialogo y el borrador anterior',
      (tester) async {
    final access = _Access((_, path, method, body) async => page([]));
    await _mount(tester, access, owner);
    await tester.pumpAndSettle();
    await tap(tester, 'Nuevo contenido');
    await tap(tester, 'Agregar texto');
    expect(find.text('Recurso de texto'), findsOneWidget);
    access.changes.add(peer);
    await tester.pumpAndSettle();
    expect(find.text('Recurso de texto'), findsNothing);
    expect(find.text('Borrador docente'), findsNothing);
    expect(find.text('Mis evaluaciones'), findsOneWidget);
  });
}
