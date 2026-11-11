import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/lesson_data.dart';
import '../models/lesson_catalog.dart';
import 'backend/backend_config.dart';
import 'backend/backend_failure.dart';

abstract interface class LessonCatalogRepository {
  factory LessonCatalogRepository.fromEnvironment() =>
      LessonCatalogRepository.configure(
        source: const String.fromEnvironment(
          'CATALOG_SOURCE',
          defaultValue: 'bundled',
        ),
        apiBaseUrl: const String.fromEnvironment('API_BASE_URL'),
        allowLocalHttp: !kReleaseMode,
      );

  factory LessonCatalogRepository.configure({
    String source = 'bundled',
    String apiBaseUrl = '',
    bool allowLocalHttp = false,
    http.Client Function()? clientFactory,
    Duration timeout = const Duration(seconds: 10),
  }) {
    if (source == 'bundled') return const BundledLessonCatalogRepository();
    if (source == 'api') {
      final config =
          BackendConfig.parse(apiBaseUrl, allowLocalHttp: allowLocalHttp);
      final base = config.baseUrl;
      if (base != null) {
        return _HttpLessonCatalogRepository(
          base: base,
          clientFactory: clientFactory ?? http.Client.new,
          timeout: timeout,
        );
      }
    }
    throw const BackendFailure(BackendFailureKind.configuration);
  }

  Future<LessonCatalog> load();
}

class BundledLessonCatalogRepository implements LessonCatalogRepository {
  const BundledLessonCatalogRepository();

  @override
  Future<LessonCatalog> load() async {
    try {
      return LessonCatalog.fromRows([
        for (final lesson in LessonData.lessons)
          {
            'id': lesson['id'],
            'unit': lesson['unit'],
            'title': lesson['title'],
            'subtitle': lesson['subtitle'],
          },
      ]);
    } on FormatException {
      throw const BackendFailure(BackendFailureKind.invalidResponse);
    }
  }
}

class _HttpLessonCatalogRepository implements LessonCatalogRepository {
  static const _maxResponseBytes = 64 * 1024;
  static const _invalidResponse =
      BackendFailure(BackendFailureKind.invalidResponse);

  final Uri base;
  final http.Client Function() clientFactory;
  final Duration timeout;

  _HttpLessonCatalogRepository({
    required this.base,
    required this.clientFactory,
    required this.timeout,
  });

  @override
  Future<LessonCatalog> load() async {
    http.Client? client;
    try {
      client = clientFactory();
      return await _fetch(client).timeout(timeout);
    } on TimeoutException {
      throw const BackendFailure(BackendFailureKind.timeout);
    } on BackendFailure {
      rethrow;
    } catch (_) {
      throw const BackendFailure(BackendFailureKind.network);
    } finally {
      client?.close();
    }
  }

  Future<LessonCatalog> _fetch(http.Client client) async {
    final request = http.Request(
      'GET',
      base.resolve('/api/v1/catalog/lessons'),
    )
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    final response = await client.send(request);
    if ({500, 502, 503, 504}.contains(response.statusCode)) {
      throw const BackendFailure(BackendFailureKind.unavailable);
    }
    if (response.statusCode != 200) {
      throw const BackendFailure(BackendFailureKind.requestRejected);
    }
    if ((response.contentLength ?? 0) > _maxResponseBytes) {
      throw _invalidResponse;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > _maxResponseBytes) {
        throw _invalidResponse;
      }
      bytes.add(chunk);
    }

    try {
      final body = jsonDecode(utf8.decode(bytes.takeBytes()));
      if (body is! Map<String, dynamic> || body.length != 1) {
        throw _invalidResponse;
      }
      return LessonCatalog.fromRows(body['data']);
    } on FormatException {
      throw _invalidResponse;
    }
  }
}
