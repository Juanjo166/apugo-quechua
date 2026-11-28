import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:duolingo_clone/services/backend/backend_failure.dart';
import 'package:duolingo_clone/services/lesson_catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class CatalogTestClient extends http.BaseClient {
  final Future<http.StreamedResponse> Function(http.BaseRequest) handler;
  int requests = 0;
  bool closed = false;

  CatalogTestClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests++;
    return handler(request);
  }

  @override
  void close() => closed = true;
}

Matcher fails(BackendFailureKind kind) =>
    isA<BackendFailure>().having((error) => error.kind, 'kind', kind);

http.StreamedResponse response(Object? body, {int status = 200}) =>
    http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(body))),
      status,
    );

void main() {
  final fixture = (jsonDecode(
    File('backend/test/fixtures/lesson-catalog.json').readAsStringSync(),
  ) as List)
      .cast<Map<String, dynamic>>();

  LessonCatalogRepository remote(
    CatalogTestClient client, {
    Duration timeout = const Duration(seconds: 10),
  }) =>
      LessonCatalogRepository.configure(
        source: 'api',
        apiBaseUrl: 'https://api.example',
        clientFactory: () => client,
        timeout: timeout,
      );

  test('por defecto usa la fuente empaquetada sin crear cliente HTTP',
      () async {
    final repository = LessonCatalogRepository.configure(
      apiBaseUrl: 'https://api.example',
      clientFactory: () => throw StateError('No se esperaba HTTP'),
    );
    expect(repository, isA<BundledLessonCatalogRepository>());
    final catalog = await repository.load();
    expect(
      catalog.lessons.map(
        (lesson) => [lesson.id, lesson.unit, lesson.title, lesson.subtitle],
      ),
      fixture.map(
          (row) => [row['id'], row['unit'], row['title'], row['subtitle']]),
    );
    expect(() => catalog.lessons.clear(), throwsUnsupportedError);
  });

  test('seleccion y origen remotos invalidos fallan antes de hacer HTTP', () {
    for (final (source, url) in [
      ('', 'https://api.example'),
      ('remote', 'https://api.example'),
      ('api', ''),
      ('api', 'http://api.example'),
      ('api', 'https://api.example/other'),
      ('api', 'https://api.example?key=private'),
      ('api', 'http://127.0.0.1:3000'),
    ]) {
      expect(
        () => LessonCatalogRepository.configure(
          source: source,
          apiBaseUrl: url,
          clientFactory: () => throw StateError('No se esperaba HTTP'),
        ),
        throwsA(fails(BackendFailureKind.configuration)),
      );
    }
    expect(
      LessonCatalogRepository.configure(
        source: 'api',
        apiBaseUrl: 'http://10.0.2.2:3000',
        allowLocalHttp: true,
      ),
      isNot(isA<BundledLessonCatalogRepository>()),
    );
  });

  test('GET publico usa ruta fija, sin token y conserva textos UTF-8',
      () async {
    final client = CatalogTestClient((request) async {
      expect(request.method, 'GET');
      expect(
          request.url.toString(), 'https://api.example/api/v1/catalog/lessons');
      expect(request.followRedirects, false);
      expect(request.headers['Accept'], 'application/json');
      expect(request.headers.containsKey('Authorization'), false);
      return response({'data': fixture});
    });
    final catalog = await remote(client).load();
    expect(catalog.lessons.map((lesson) => lesson.id),
        List.generate(30, (i) => i + 1));
    expect(catalog.lessons[23].subtitle, fixture[23]['subtitle']);
    expect(client.requests, 1);
    expect(client.closed, true);
  });

  test('rechaza listas incompletas, duplicadas y tipos o unidades invalidos',
      () async {
    for (final body in [
      {'data': fixture.take(29).toList()},
      {
        'data': [...fixture, fixture.last]
      },
      {
        'data': [fixture[1], ...fixture.skip(1)]
      },
      {
        'data': [fixture[1], fixture.first, ...fixture.skip(2)]
      },
      {'data': {}},
      {'data': fixture, 'extra': true},
      for (final change in [
        {'id': 31},
        {'id': '1'},
        {'unit': 2},
        {'title': null},
        {'subtitle': ' \t'},
        {'questions': []},
      ])
        {
          'data': [
            {...fixture.first, ...change},
            ...fixture.skip(1)
          ]
        },
    ]) {
      final client = CatalogTestClient((_) async => response(body));
      await expectLater(
        remote(client).load(),
        throwsA(fails(BackendFailureKind.invalidResponse)),
      );
      expect(client.closed, true);
    }
  });

  test('rechaza JSON malformado, UTF-8 invalido o cuerpo excesivo', () async {
    for (final bytes in [
      [123],
      [255],
      List<int>.filled(64 * 1024 + 1, 32),
    ]) {
      final client = CatalogTestClient(
        (_) async => http.StreamedResponse(Stream.value(bytes), 200),
      );
      await expectLater(
        remote(client).load(),
        throwsA(fails(BackendFailureKind.invalidResponse)),
      );
      expect(client.closed, true);
    }
  });

  test('503 y 401 no reintentan ni activan la fuente local', () async {
    for (final (status, kind) in [
      (503, BackendFailureKind.unavailable),
      (401, BackendFailureKind.requestRejected),
      (302, BackendFailureKind.requestRejected),
    ]) {
      final client =
          CatalogTestClient((_) async => response({}, status: status));
      await expectLater(remote(client).load(), throwsA(fails(kind)));
      expect(client.requests, 1);
      expect(client.closed, true);
    }
  });

  test('timeout incluye el cuerpo y cierra el cliente', () async {
    final stream = StreamController<List<int>>();
    final client = CatalogTestClient(
        (_) async => http.StreamedResponse(stream.stream, 200));
    try {
      await expectLater(
        remote(client, timeout: const Duration(milliseconds: 30)).load(),
        throwsA(fails(BackendFailureKind.timeout)),
      );
      expect(client.requests, 1);
      expect(client.closed, true);
    } finally {
      await stream.close();
    }
  });

  test('errores de red no exponen el detalle del transporte', () async {
    final client = CatalogTestClient(
      (_) async => throw StateError('detalle interno'),
    );
    await expectLater(
      remote(client).load(),
      throwsA(fails(BackendFailureKind.network)),
    );
    expect(client.closed, true);
  });
}
