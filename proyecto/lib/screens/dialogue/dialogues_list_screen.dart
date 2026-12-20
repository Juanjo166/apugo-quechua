import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import '../../data/dialogue_data.dart';
import '../../widgets/apugo_ui.dart';
import 'dialogue_screen.dart';

/// Lista de diálogos agrupada por dificultad, con el mismo lenguaje visual
/// del camino de lecciones: banner de color, divisores por nivel y tarjetas
/// con relieve.
class DialoguesListScreen extends StatelessWidget {
  const DialoguesListScreen({super.key});

  static const _green = Color(0xFF2E9E57);

  /// Nivel → (título, color, ícono del divisor).
  static const _levels = <String, (String, Color, IconData)>{
    'básico': ('Básico', Color(0xFF2E9E57), Icons.spa_rounded),
    'intermedio': ('Intermedio', Color(0xFFE8892B), Icons.eco_rounded),
    'avanzado': ('Avanzado', Color(0xFFE5484D), Icons.park_rounded),
  };

  /// Ícono propio de cada diálogo (en lugar del emoji de los datos).
  static const _icons = <int, IconData>{
    1: Icons.waving_hand_rounded,
    2: Icons.shopping_basket_rounded,
    3: Icons.explore_rounded,
    4: Icons.restaurant_rounded,
    5: Icons.handshake_rounded,
    6: Icons.directions_bus_rounded,
    7: Icons.local_hospital_rounded,
    8: Icons.celebration_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final dialogues = DialogueData.dialogues;

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        title: Text('Diálogos',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
        centerTitle: true,
        backgroundColor: context.scaffoldBg,
        foregroundColor: context.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: Container(height: 2, color: context.borderColor),
        ),
      ),
      body: ResponsiveBody(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
          children: [
            _buildBanner(context, dialogues.length),
            for (final entry in _levels.entries) ...[
              const SizedBox(height: 28),
              _buildLevelHeader(context, entry.value),
              const SizedBox(height: 14),
              for (final d
                  in dialogues.where((d) => d['difficulty'] == entry.key))
                _buildDialogueCard(context, d, entry.value.$2),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBanner(BuildContext context, int total) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        color: _green,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: [
          BoxShadow(color: AppColors.depth(_green), offset: const Offset(0, 5)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CONVERSACIONES · $total DIÁLOGOS',
                    style: AppFonts.caps.copyWith(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.85))),
                const SizedBox(height: 6),
                const Text(
                  'Practica quechua en situaciones reales',
                  style: TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 22,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Escucha, responde y gana XP en cada conversación.',
                  style: TextStyle(
                      fontSize: 14, color: Colors.white.withValues(alpha: 0.9)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Ilustración: dos globos de conversación superpuestos.
          SizedBox(
            width: 92,
            height: 80,
            child: Stack(children: [
              Positioned(
                left: 0,
                top: 0,
                child: _bubble(Icons.chat_bubble_rounded, 58,
                    Colors.white.withValues(alpha: 0.95), _green),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: _bubble(Icons.chat_rounded, 46, const Color(0xFFE8A317),
                    Colors.white),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _bubble(IconData icon, double size, Color bg, Color fg) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: Icon(icon, color: fg, size: size * 0.55),
      );

  Widget _buildLevelHeader(
      BuildContext context, (String, Color, IconData) level) {
    final (title, color, icon) = level;
    return Row(children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
          boxShadow: [
            BoxShadow(
                color: AppColors.depth(color), offset: const Offset(0, 3)),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
      const SizedBox(width: 12),
      Expanded(child: ApuSectionDivider(label: title, color: color)),
    ]);
  }

  Widget _buildDialogueCard(
    BuildContext context,
    Map<String, dynamic> dialogue,
    Color accent,
  ) {
    final text = Theme.of(context).textTheme;
    final icon = _icons[dialogue['id']] ?? Icons.forum_rounded;
    final subtitleColor =
        context.isDark ? Color.lerp(accent, Colors.white, 0.25)! : accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ApuPressable(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DialogueScreen(
              dialogueId: dialogue['id'],
              dialogueTitle: dialogue['title'],
            ),
          ),
        ),
        child: Row(
          children: [
            // Placa ilustrada con el color del nivel.
            Container(
              width: 58,
              height: 58,
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(accent, Colors.white, 0.2)!, accent],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.depth(accent),
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 30),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dialogue['title'],
                      style: text.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(dialogue['subtitle'],
                      style: text.bodyMedium?.copyWith(
                          color: subtitleColor,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic)),
                  const SizedBox(height: 2),
                  Text(dialogue['description'], style: text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.bolt_rounded,
                      color: Color(0xFFE8A317), size: 20),
                  Text('${dialogue['xpReward']} XP',
                      style: AppFonts.caps.copyWith(
                          fontSize: 13, color: const Color(0xFFE8A317))),
                ]),
                const SizedBox(height: 8),
                Icon(Icons.chevron_right_rounded,
                    color: context.textSecondary, size: 26),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
