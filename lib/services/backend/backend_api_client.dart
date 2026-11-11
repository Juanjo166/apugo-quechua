import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'backend_config.dart';
import 'backend_failure.dart';
import 'session_token_provider.dart';

enum AccountEndpoint { bootstrap, me }

class BackendApiClient {
  final BackendConfig config;
  final SessionTokenProvider tokens;
  final http.Client Function() _clientFactory;
  final Duration timeout;

  BackendApiClient({
    required this.config,
    required this.tokens,
    http.Client Function()? clientFactory,
    this.timeout = const Duration(seconds: 10),
  }) : _clientFactory = clientFactory ?? http.Client.new;

  Future<Map<String, dynamic>> requestAccount(AccountEndpoint endpoint) async {
    final base = config.baseUrl;
    if (base == null) throw const BackendFailure(BackendFailureKind.disabled);
    final session = tokens.captureSession();
    if (session == null) {
      throw const BackendFailure(BackendFailureKind.sessionExpired);
    }
    final client = _clientFactory();
    var expired = false;
    void check() {
      if (expired) throw const BackendFailure(BackendFailureKind.timeout);
      if (!tokens.isCurrent(session)) {
        throw const BackendFailure(BackendFailureKind.sessionChanged);
      }
    }

    Future<Map<String, dynamic>> execute() async {
      for (var attempt = 0; attempt < 2; attempt++) {
        check();
        final token =
            await tokens.getIdToken(session, forceRefresh: attempt == 1);
        check();
        if (token == null || token.isEmpty || RegExp(r'\s').hasMatch(token)) {
          throw const BackendFailure(BackendFailureKind.sessionExpired);
        }
        final bootstrap = endpoint == AccountEndpoint.bootstrap;
        final request = http.Request(
          bootstrap ? 'POST' : 'GET',
          base.resolve(bootstrap ? '/api/v1/auth/bootstrap' : '/api/v1/me'),
        )
          ..followRedirects = false
          ..headers.addAll(
              {'Authorization': 'Bearer $token', 'Accept': 'application/json'});
        final response =
            await http.Response.fromStream(await client.send(request));
        check();
        if (response.statusCode == 401 && attempt == 0) continue;
        switch (response.statusCode) {
          case 200:
            try {
              final body = jsonDecode(response.body);
              if (body is Map<String, dynamic> &&
                  body['data'] is Map<String, dynamic>) {
                return body['data'] as Map<String, dynamic>;
              }
            } catch (_) {
              // El contenido remoto no se incorpora al error ni a logs.
            }
            throw const BackendFailure(BackendFailureKind.invalidResponse);
          case 401:
            throw const BackendFailure(BackendFailureKind.sessionExpired);
          case 403:
            throw const BackendFailure(BackendFailureKind.accountInactive);
          case 500:
          case 502:
          case 503:
          case 504:
            throw const BackendFailure(BackendFailureKind.unavailable);
          default:
            throw const BackendFailure(BackendFailureKind.requestRejected);
        }
      }
      throw const BackendFailure(BackendFailureKind.sessionExpired);
    }

    try {
      return await execute().timeout(timeout);
    } on TimeoutException {
      expired = true;
      throw const BackendFailure(BackendFailureKind.timeout);
    } on BackendFailure {
      rethrow;
    } catch (_) {
      throw const BackendFailure(BackendFailureKind.network);
    } finally {
      expired = true;
      client.close();
    }
  }
}
