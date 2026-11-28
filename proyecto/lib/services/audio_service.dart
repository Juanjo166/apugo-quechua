import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servicio singleton para manejar todos los efectos de sonido de la app
class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  AudioPlayer? _effectPlayer;
  bool _soundEnabled = true;
  bool _initialized = false;

  static const Map<String, List<int>> _soundTones = {
    'correct': [660, 880],
    'wrong': [280, 190],
    'achievement': [523, 659, 784, 1047],
    'lesson_complete': [523, 659, 784],
    'lose_heart': [330, 220],
    'tap': [620],
    'level_up': [523, 784, 1047],
    'streak': [587, 784, 988],
    'tick': [900],
    'game_over': [330, 247, 165],
  };

  final Map<String, Uint8List> _soundCache = {};

  bool get _usesSystemSound =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Inicializa el servicio de audio
  Future<void> init() async {
    if (_initialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      _soundEnabled = prefs.getBool('soundEnabled') ?? true;

      // audioplayers_windows publica eventos desde un hilo no compatible con
      // Flutter y puede abortar el proceso. Windows usa el sonido del sistema.
      if (!_usesSystemSound) {
        _effectPlayer = AudioPlayer();
        await _effectPlayer!.setReleaseMode(ReleaseMode.stop);
        await _effectPlayer!.setVolume(0.5);
      }

      _initialized = true;
    } catch (e) {
      debugPrint('Error inicializando AudioService: $e');
    }
  }

  /// Verifica si el sonido está habilitado
  bool get isSoundEnabled => _soundEnabled;

  /// Habilita o deshabilita los sonidos
  Future<void> setSoundEnabled(bool enabled) async {
    _soundEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('soundEnabled', enabled);
  }

  /// Toggle de sonido
  Future<void> toggleSound() async {
    await setSoundEnabled(!_soundEnabled);
  }

  /// Reproduce efectos generados localmente para que funcionen sin conexión.
  Future<void> _playSound(String soundKey) async {
    if (!_soundEnabled) return;

    if (_usesSystemSound) {
      await SystemSound.play(SystemSoundType.click);
      return;
    }

    final tones = _soundTones[soundKey];
    if (tones == null) return;

    try {
      final player = _effectPlayer ??= AudioPlayer();
      final bytes = _soundCache.putIfAbsent(
        soundKey,
        () => _buildWav(tones),
      );
      await player.stop();
      await player.play(BytesSource(bytes));
    } catch (e) {
      debugPrint('Error reproduciendo sonido: $e');
    }
  }

  Uint8List _buildWav(List<int> frequencies) {
    const sampleRate = 22050;
    const toneDurationMs = 95;
    const gapDurationMs = 18;
    const bytesPerSample = 2;

    const toneSamples = sampleRate * toneDurationMs ~/ 1000;
    const gapSamples = sampleRate * gapDurationMs ~/ 1000;
    final sampleCount = frequencies.length * toneSamples +
        math.max(0, frequencies.length - 1) * gapSamples;
    final dataLength = sampleCount * bytesPerSample;
    final data = ByteData(44 + dataLength);

    void writeText(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        data.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    writeText(0, 'RIFF');
    data.setUint32(4, 36 + dataLength, Endian.little);
    writeText(8, 'WAVE');
    writeText(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * bytesPerSample, Endian.little);
    data.setUint16(32, bytesPerSample, Endian.little);
    data.setUint16(34, 16, Endian.little);
    writeText(36, 'data');
    data.setUint32(40, dataLength, Endian.little);

    var sampleOffset = 0;
    for (var toneIndex = 0; toneIndex < frequencies.length; toneIndex++) {
      final frequency = frequencies[toneIndex];
      for (var i = 0; i < toneSamples; i++) {
        final progress = i / toneSamples;
        final attack = math.min(1.0, i / (sampleRate * 0.008));
        final envelope = attack * math.pow(1 - progress, 1.6);
        final wave = math.sin(2 * math.pi * frequency * i / sampleRate);
        final sample = (wave * envelope * 11000).round();
        data.setInt16(
          44 + sampleOffset * bytesPerSample,
          sample,
          Endian.little,
        );
        sampleOffset++;
      }

      if (toneIndex < frequencies.length - 1) {
        sampleOffset += gapSamples;
      }
    }

    return data.buffer.asUint8List();
  }

  // ==================== SONIDOS DE LA APP ====================

  /// Sonido de respuesta correcta ✅
  Future<void> playCorrect() async {
    await _playSound('correct');
  }

  /// Sonido de respuesta incorrecta ❌
  Future<void> playWrong() async {
    await _playSound('wrong');
  }

  /// Sonido de logro desbloqueado 🏆
  Future<void> playAchievement() async {
    await _playSound('achievement');
  }

  /// Sonido de lección completada 🎉
  Future<void> playLessonComplete() async {
    await _playSound('lesson_complete');
  }

  /// Sonido de perder corazón 💔
  Future<void> playLoseHeart() async {
    await _playSound('lose_heart');
  }

  /// Sonido de tap/selección 👆
  Future<void> playTap() async {
    await _playSound('tap');
  }

  /// Sonido de subir de nivel ⬆️
  Future<void> playLevelUp() async {
    await _playSound('level_up');
  }

  /// Sonido de racha 🔥
  Future<void> playStreak() async {
    await _playSound('streak');
  }

  /// Sonido de countdown/timer ⏰
  Future<void> playTick() async {
    await _playSound('tick');
  }

  /// Sonido de game over 💀
  Future<void> playGameOver() async {
    await _playSound('game_over');
  }

  /// Libera recursos
  void dispose() {
    _effectPlayer?.dispose();
  }
}
