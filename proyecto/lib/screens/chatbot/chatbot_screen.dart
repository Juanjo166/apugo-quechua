import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../models/chat_message.dart';
import '../../models/chatbot_context.dart';
import '../../models/user_progress.dart';
import '../../services/chatbot_service.dart';
import '../../services/firestore_service.dart';
import '../../widgets/markdown_text.dart';

/// Chat con el tutor de quechua.
///
/// Se abre a pantalla completa por encima de HomeScreen; no es una pestaña más
/// del PageView.
class ChatbotScreen extends StatefulWidget {
  /// Lección sobre la que preguntar. Si es null se usa la siguiente
  /// desbloqueada del usuario.
  final int? lessonNumber;
  final Future<UserProgress?> Function()? loadProgress;

  const ChatbotScreen({super.key, this.lessonNumber, this.loadProgress});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final ChatbotService _chatbot = ChatbotService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocus = FocusNode();

  ChatbotContext _context = ChatbotContext.empty();
  bool _isSending = false;
  Timer? _cooldownTimer;

  static const _suggestions = [
    '¿Qué significa "Napaykullayki"?',
    '¿Cómo se saluda en quechua?',
    'Explícame los números del 1 al 5',
  ];

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  Future<void> _loadContext() async {
    UserProgress? progress;
    try {
      final loadProgress = widget.loadProgress;
      progress = await (loadProgress == null
          ? FirestoreService().getUserProgress()
          : loadProgress());
    } catch (_) {
      // Sin progreso el tutor sigue siendo útil, solo pierde contexto.
      progress = null;
    }

    if (!mounted) return;
    setState(() {
      _context = ChatbotContext.fromProgress(
        progress,
        lessonNumber: widget.lessonNumber,
      );
    });
  }

  bool get _isOnCooldown => _chatbot.remainingCooldown > Duration.zero;

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _isSending || _isOnCooldown) return;

    _controller.clear();
    setState(() => _isSending = true);
    _scrollToBottom();

    await _chatbot.send(text, _context);

    if (!mounted) return;
    setState(() => _isSending = false);
    _scrollToBottom();
    _startCooldownTicker();
  }

  /// Refresca el botón mientras dura la espera entre mensajes.
  void _startCooldownTicker() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (!mounted || !_isOnCooldown) {
        timer.cancel();
        if (mounted) setState(() {});
        return;
      }
      setState(() {});
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = _chatbot.history;

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tutor de quechua',
              style: TextStyle(
                color: context.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            if (_context.lessonTitle.isNotEmpty)
              Text(
                'Lección ${_context.lessonNumber}: ${_context.lessonTitle}',
                style: TextStyle(color: context.textSecondary, fontSize: 12),
              ),
          ],
        ),
        actions: [
          if (messages.isNotEmpty)
            IconButton(
              tooltip: 'Borrar conversación',
              icon: Icon(Icons.delete_outline_rounded, color: context.iconDefault),
              onPressed: () {
                setState(_chatbot.clear);
              },
            ),
        ],
      ),
      body: ResponsiveBody(
        maxWidth: 700,
        child: Column(
          children: [
            Expanded(
              child: messages.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      itemCount: messages.length + (_isSending ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= messages.length) {
                          return const _TypingBubble();
                        }
                        return _MessageBubble(message: messages[index]);
                      },
                    ),
            ),
            _buildComposer(),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.forum_rounded,
                size: 44, color: AppColors.primary),
          ),
          const SizedBox(height: 20),
          Text(
            '¿Tienes dudas con el quechua?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pregúntame sobre vocabulario, pronunciación o gramática. '
            'Te doy pistas, pero no te resuelvo los ejercicios.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 24),
          ..._suggestions.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton(
                onPressed: _isSending ? null : () => _send(s),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  side: BorderSide(color: context.borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  s,
                  style: TextStyle(color: context.textPrimary),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    final cooldown = _chatbot.remainingCooldown;
    final blocked = _isSending || cooldown > Duration.zero;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(top: BorderSide(color: context.dividerClr)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _inputFocus,
                enabled: !_isSending,
                maxLength: ChatbotService.maxMessageChars,
                maxLines: 4,
                minLines: 1,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: TextStyle(color: context.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Escribe tu pregunta...',
                  hintStyle: TextStyle(color: context.textSecondary),
                  counterText: '',
                  filled: true,
                  fillColor: context.fieldColor,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 48,
              height: 48,
              child: ElevatedButton(
                onPressed: blocked ? null : () => _send(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: context.borderColor,
                  shape: const CircleBorder(),
                  padding: EdgeInsets.zero,
                ),
                child: cooldown > Duration.zero
                    ? Text(
                        '${cooldown.inSeconds + 1}',
                        style: TextStyle(
                          color: context.textSecondary,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : const Icon(Icons.send_rounded,
                        color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    final Color background;
    final Color textColor;

    if (message.isError) {
      background = AppColors.error.withValues(alpha: context.isDark ? 0.18 : 0.10);
      textColor = context.isDark ? Colors.white : AppColors.error;
    } else if (isUser) {
      background = AppColors.primary;
      textColor = Colors.white;
    } else {
      background = context.cardColor;
      textColor = context.textPrimary;
    }

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: isUser || message.isError
              ? null
              : Border.all(color: context.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.isError) ...[
              const Icon(Icons.error_outline_rounded,
                  size: 18, color: AppColors.error),
              const SizedBox(width: 8),
            ],
            Flexible(
              // Solo la respuesta del tutor puede traer markdown. Lo que
              // escribe el usuario se muestra tal cual —si teclea asteriscos,
              // debe verlos— y los errores son cadenas nuestras, sin formato.
              child: message.isUser || message.isError
                  ? SelectableText(
                      message.text,
                      style: TextStyle(color: textColor, height: 1.35),
                    )
                  : MarkdownText(
                      message.text,
                      style: TextStyle(color: textColor, height: 1.35),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(16),
          ),
          border: Border.all(color: context.borderColor),
        ),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
            backgroundColor: context.borderColor,
          ),
        ),
      ),
    );
  }
}
