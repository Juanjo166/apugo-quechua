/// Un mensaje del chat con el tutor.
class ChatMessage {
  final ChatRole role;
  final String text;

  /// Marca los mensajes que representan un fallo (sin conexión, tutor caído).
  /// Se pintan distinto y no se envían como historial al modelo.
  final bool isError;

  const ChatMessage({
    required this.role,
    required this.text,
    this.isError = false,
  });

  const ChatMessage.user(this.text)
      : role = ChatRole.user,
        isError = false;

  const ChatMessage.assistant(this.text)
      : role = ChatRole.assistant,
        isError = false;

  const ChatMessage.error(this.text)
      : role = ChatRole.assistant,
        isError = true;

  bool get isUser => role == ChatRole.user;

  /// Formato que espera la API (compatible con OpenAI).
  Map<String, String> toApiJson() => {
        'role': role == ChatRole.user ? 'user' : 'assistant',
        'content': text,
      };
}

enum ChatRole { user, assistant }
