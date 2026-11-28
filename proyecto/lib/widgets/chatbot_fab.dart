import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/user_progress.dart';
import '../screens/chatbot/chatbot_screen.dart';

/// Botón flotante que abre el tutor de quechua.
///
/// Va en el `floatingActionButton` del Scaffold, no en un Stack: así Flutter
/// lo eleva por encima de la barra de navegación inferior sin tener que
/// replicar a mano su altura, el SafeArea y los márgenes compactos.
class ChatbotFab extends StatelessWidget {
  const ChatbotFab({super.key, this.loadProgress});

  final Future<UserProgress?> Function()? loadProgress;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'chatbot-fab',
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      tooltip: 'Pregúntale al tutor',
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => ChatbotScreen(loadProgress: loadProgress),
          ),
        );
      },
      child: const Icon(Icons.forum_rounded),
    );
  }
}
