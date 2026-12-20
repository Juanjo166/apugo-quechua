import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../models/chat_message.dart';
import '../../models/chatbot_context.dart';
import '../../models/user_progress.dart';
import '../../services/chatbot_service.dart';
import '../../services/firestore_service.dart';
import '../../widgets/apugo_ui.dart';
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
        backgroundColor: context.scaffoldBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: Container(height: 2, color: context.borderColor),
        ),
        title: Row(
          children: [
            const _TutorAvatar(size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tutor de quechua',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    _context.lessonTitle.isNotEmpty
                        ? 'Lección ${_context.lessonNumber}: ${_context.lessonTitle}'
                        : 'Asistente con IA · te da pistas, no respuestas',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(color: context.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (messages.isNotEmpty)
            IconButton(
              tooltip: 'Borrar conversación',
              icon: Icon(Icons.delete_outline_rounded,
                  color: context.iconDefault),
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
          const _TutorAvatar(size: 104),
          const SizedBox(height: 20),
          Text(
            '¿Tienes dudas con el quechua?',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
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
              child: ApuPressable(
                onTap: _isSending ? null : () => _send(s),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  Icon(Icons.chat_bubble_outline_rounded,
                      size: 20, color: context.primaryAction),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: context.textSecondary),
                ]),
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
        color: context.scaffoldBg,
        border: Border(top: BorderSide(color: context.borderColor, width: 2)),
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
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        BorderSide(color: context.borderColor, width: 2),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        BorderSide(color: context.borderColor, width: 2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        const BorderSide(color: AppColors.brand, width: 2),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: 'Enviar',
              child: GestureDetector(
                onTap: blocked ? null : () => _send(),
                child: AnimatedContainer(
                  duration: AppMotion.stateChange,
                  width: 50,
                  height: 50,
                  margin: const EdgeInsets.only(bottom: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: blocked ? context.borderColor : AppColors.primary,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: blocked
                            ? context.borderColor
                            : AppColors.primaryDark,
                        offset: const Offset(0, 4),
                      ),
                    ],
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
                          color: Colors.white, size: 22),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avatar del tutor: círculo turquesa con relieve y globo de chat.
class _TutorAvatar extends StatelessWidget {
  const _TutorAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFF00A6C8);
    return Container(
      width: size,
      height: size,
      margin: EdgeInsets.only(bottom: size * 0.06),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, 0.2)!, color],
        ),
        boxShadow: [
          BoxShadow(
              color: AppColors.depth(color), offset: Offset(0, size * 0.06)),
        ],
      ),
      child: Icon(Icons.forum_rounded, color: Colors.white, size: size * 0.5),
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
      background =
          AppColors.error.withValues(alpha: context.isDark ? 0.18 : 0.10);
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
              : Border.all(color: context.borderColor, width: 2),
          boxShadow: isUser
              ? const [
                  BoxShadow(color: AppColors.primaryDark, offset: Offset(0, 3))
                ]
              : null,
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
          border: Border.all(color: context.borderColor, width: 2),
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
