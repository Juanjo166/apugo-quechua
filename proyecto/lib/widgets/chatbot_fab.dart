import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/user_progress.dart';
import '../screens/chatbot/chatbot_screen.dart';

/// Botón flotante que abre el tutor de quechua.
///
/// Va en el `floatingActionButton` del Scaffold, no en un Stack: así Flutter
/// lo eleva por encima de la barra de navegación inferior sin tener que
/// replicar a mano su altura, el SafeArea y los márgenes compactos.
///
/// Es un círculo con relieve inferior que se hunde al presionarlo, como el
/// resto de botones de la app.
class ChatbotFab extends StatefulWidget {
  const ChatbotFab({super.key, this.loadProgress});

  final Future<UserProgress?> Function()? loadProgress;

  @override
  State<ChatbotFab> createState() => _ChatbotFabState();
}

class _ChatbotFabState extends State<ChatbotFab> {
  static const _color = Color(0xFF00A6C8);
  static const _size = 64.0;
  static const _depth = 5.0;
  bool _pressed = false;

  void _open() {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ChatbotScreen(loadProgress: widget.loadProgress),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final drop = _pressed ? 0.0 : _depth;
    return Semantics(
      button: true,
      label: 'Pregúntale al tutor',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Tutor IA',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTapDown: (_) => setState(() => _pressed = true),
            onTapCancel: () => setState(() => _pressed = false),
            onTapUp: (_) => setState(() => _pressed = false),
            onTap: _open,
            child: SizedBox(
              width: _size,
              height: _size + _depth,
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 80),
                padding: EdgeInsets.only(top: _depth - drop),
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: _size,
                    height: _size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(_color, Colors.white, 0.2)!,
                          _color,
                        ],
                      ),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.depth(_color),
                            offset: Offset(0, drop)),
                      ],
                    ),
                    child: const Icon(Icons.forum_rounded,
                        color: Colors.white, size: 30),
                  ),
                  // Distintivo "IA" en la esquina.
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8A317),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text('IA',
                          style: AppFonts.caps
                              .copyWith(fontSize: 10, color: Colors.white)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
