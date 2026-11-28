import 'dart:convert';

import 'package:duolingo_clone/models/chatbot_context.dart';
import 'package:duolingo_clone/services/chatbot_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('el chatbot usa una URL completa en plataformas nativas', () {
    if (kIsWeb) return;

    final endpoint = ChatbotService.endpoint();
    expect(endpoint.scheme, 'https');
    expect(endpoint.host, 'apugo-quechua.vercel.app');
    expect(endpoint.path, '/api/chatbot');
  });

  for (final status in [429, 502, 504]) {
    test('el tutor se puede volver a usar despues de un $status', () async {
      final service = ChatbotService()..clear();
      addTearDown(service.clear);
      var requests = 0;
      const message = 'Intenta de nuevo en un momento.';

      final client = MockClient((request) async {
        if (++requests == 1) {
          return http.Response(jsonEncode({'error': message}), status);
        }
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        expect(payload['history'], [
          {'role': 'user', 'content': 'Como se dice hola?'},
        ]);
        return http.Response(jsonEncode({'reply': 'Allin punchaw'}), 200);
      });
      addTearDown(client.close);

      await http.runWithClient(() async {
        final context = ChatbotContext.empty();
        final failure = await service.send('Como se dice hola?', context);
        expect(failure.isError, isTrue);
        expect(failure.text, message);

        final reply = await service.send('Como saludo de dia?', context);
        expect(reply.isError, isFalse);
        expect(reply.text, 'Allin punchaw');
      }, () => client);
      expect(requests, 2);
    });
  }
}
