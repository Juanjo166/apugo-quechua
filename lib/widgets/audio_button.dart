import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../services/pronunciation_service.dart';
import '../data/pronunciation_data.dart';

/// Widget de botón de audio para pronunciación
/// Muestra un botón de speaker y opcionalmente la guía fonética
class AudioButton extends StatefulWidget {
  final String text;
  final double size;
  final Color? color;
  final bool showPhoneticGuide;
  final bool slowMode;

  const AudioButton({
    super.key,
    required this.text,
    this.size = 24,
    this.color,
    this.showPhoneticGuide = false,
    this.slowMode = false,
  });

  @override
  State<AudioButton> createState() => _AudioButtonState();
}

class _AudioButtonState extends State<AudioButton>
    with SingleTickerProviderStateMixin {
  final PronunciationService _pronunciationService = PronunciationService();
  bool _isPlaying = false;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _playAudio() async {
    if (_isPlaying) {
      await _pronunciationService.stop();
      setState(() => _isPlaying = false);
      return;
    }

    setState(() => _isPlaying = true);
    _animationController.forward();

    if (widget.slowMode) {
      await _pronunciationService.speakSlow(widget.text);
    } else {
      await _pronunciationService.speak(widget.text);
    }

    // Esperar un momento antes de resetear el estado
    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) {
      setState(() => _isPlaying = false);
      _animationController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).primaryColor;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _playAudio,
            borderRadius: BorderRadius.circular(50),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _isPlaying ? color.withValues(alpha: 0.2) : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: color.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  _isPlaying ? Icons.volume_up : Icons.volume_up_outlined,
                  key: ValueKey(_isPlaying),
                  size: widget.size,
                  color: color,
                ),
              ),
            ),
          ),
        ),
        if (widget.showPhoneticGuide) ...[
          const SizedBox(height: 4),
          Text(
            _pronunciationService.getPhoneticGuide(widget.text),
            style: TextStyle(
              fontSize: 11,
              color: context.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }
}

/// Card de pronunciación completa con palabra, audio y guía
class PronunciationCard extends StatelessWidget {
  final String quechuaWord;
  final String? spanishTranslation;
  final bool showTip;

  const PronunciationCard({
    super.key,
    required this.quechuaWord,
    this.spanishTranslation,
    this.showTip = true,
  });

  @override
  Widget build(BuildContext context) {
    final info = PronunciationData.getPronunciationInfo(quechuaWord);
    final guide = info?['guide'] ?? PronunciationData.getPhoneticGuide(quechuaWord);
    final tip = info?['tip'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quechuaWord,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purple.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            guide,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.purple[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (spanishTranslation != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        spanishTranslation!,
                        style: TextStyle(
                          fontSize: 16,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Column(
                children: [
                  AudioButton(
                    text: quechuaWord,
                    size: 28,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 8),
                  AudioButton(
                    text: quechuaWord,
                    size: 20,
                    color: Colors.blue,
                    slowMode: true,
                  ),
                  const Text(
                    'Lento',
                    style: TextStyle(fontSize: 10, color: Colors.blue),
                  ),
                ],
              ),
            ],
          ),
          if (showTip && tip != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.lightbulb_outline, color: Colors.amber[700], size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tip,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.amber[800],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Botón inline para audio (más pequeño, para usar en textos)
class InlineAudioButton extends StatelessWidget {
  final String text;
  final Color? color;

  const InlineAudioButton({
    super.key,
    required this.text,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AudioButton(
      text: text,
      size: 18,
      color: color ?? Colors.blue,
    );
  }
}
