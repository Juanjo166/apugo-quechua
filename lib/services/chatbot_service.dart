import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/chat_message.dart';
import '../models/chatbot_context.dart';

/// Cliente del tutor de quechua.
///
/// Habla con `/api/chatbot`, la función serverless de Vercel que guarda la
/// clave de Groq. La app nunca ve esa clave.
///
/// Sigue el patrón de AudioService y PronunciationService: singleton alcanzado
/// por construcción directa. El historial vive en memoria y muere con la
/// sesión; no se persiste en Firestore.
class ChatbotService {
  static final ChatbotService _instance = ChatbotService._internal();
  factory ChatbotService() => _instance;
  ChatbotService._internal();

  /// Base del endpoint.
  ///
  /// Vacío en web significa ruta relativa: en producción la app y la función
  /// comparten origen, así que no hace falta conocer el dominio ni lidiar con
  /// CORS. Para móvil, escritorio o `flutter run -d chrome` hay que pasar
  /// `--dart-define=CHATBOT_API_BASE=https://tu-dominio.vercel.app`.
  static const String _apiBase =
      String.fromEnvironment('CHATBOT_API_BASE', defaultValue: '');

  /// Espera mínima entre mensajes. Es el freno de consumo del free tier de
  /// Groq: sin él, mantener pulsado enviar agota la cuota de todos.
  static const Duration cooldown = Duration(seconds: 3);

  /// Debe coincidir con MAX_MESSAGE_CHARS de api/chatbot.js.
  static const int maxMessageChars = 500;

  /// Turnos que se reenvían como contexto. Debe coincidir con
  /// MAX_HISTORY_MESSAGES de api/chatbot.js.
  static const int maxHistoryMessages = 10;

  static const Duration _timeout = Duration(seconds: 25);

  final List<ChatMessage> _history = [];
  DateTime? _lastSentAt;

  List<ChatMessage> get history => List.unmodifiable(_history);

  /// Tiempo que falta para poder enviar otro mensaje.
  Duration get remainingCooldown {
    final last = _lastSentAt;
    if (last == null) return Duration.zero;
    final elapsed = DateTime.now().difference(last);
    return elapsed >= cooldown ? Duration.zero : cooldown - elapsed;
  }

  void clear() {
    _history.clear();
    _lastSentAt = null;
  }

  static Uri endpoint() => Uri.parse(
        _apiBase.isEmpty && kIsWeb
            ? '/api/chatbot'
            : '${_apiBase.isEmpty ? '' : _apiBase}/api/chatbot',
      );

  /// Historial que se envía al modelo: sin los mensajes de error, porque no
  /// son parte de la conversación real.
  List<Map<String, String>> _historyPayload() => _history
      .where((m) => !m.isError)
      .toList()
      .reversed
      .take(maxHistoryMessages)
      .toList()
      .reversed
      .map((m) => m.toApiJson())
      .toList();

  /// Envía un mensaje y añade al historial tanto la pregunta como la respuesta.
  ///
  /// No lanza: los fallos se devuelven como [ChatMessage.error] para que la
  /// pantalla los pinte como un mensaje más.
  Future<ChatMessage> send(String message, ChatbotContext context) async {
    final text = message.trim();
    if (text.isEmpty) {
      return const ChatMessage.error('Escribe una pregunta primero.');
    }

    final payloadHistory = _historyPayload();
    _history.add(ChatMessage.user(text));
    _lastSentAt = DateTime.now();

    late final ChatMessage reply;

    try {
      final response = await http
          .post(
            endpoint(),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'message': text.length > maxMessageChars
                  ? text.substring(0, maxMessageChars)
                  : text,
              'history': payloadHistory,
              'context': context.toJson(),
            }),
          )
          .timeout(_timeout);

      reply = _parseResponse(response.statusCode, response.body);
    } catch (e) {
      debugPrint('Error hablando con el tutor: $e');
      reply = const ChatMessage.error(
        'No pude conectar con el tutor. Revisa tu conexión e inténtalo de nuevo.',
      );
    }

    _history.add(reply);
    return reply;
  }

  /// La función serverless devuelve siempre JSON, con `reply` en el caso bueno
  /// y `error` ya redactado en español en el malo.
  static ChatMessage _parseResponse(int statusCode, String body) {
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {
      data = null;
    }

    if (statusCode == 200) {
      final reply = (data?['reply'] as String?)?.trim() ?? '';
      return reply.isEmpty
          ? const ChatMessage.error(
              'El tutor no supo qué responder. Prueba a reformular tu pregunta.',
            )
          : ChatMessage.assistant(reply);
    }

    final error = (data?['error'] as String?)?.trim();
    return ChatMessage.error(
      error?.isNotEmpty == true
          ? error!
          : 'El tutor no está disponible ahora mismo. Inténtalo en unos minutos.',
    );
  }
}
