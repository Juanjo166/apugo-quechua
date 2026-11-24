import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servicio singleton para manejar todos los efectos de sonido de la app
class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  final AudioPlayer _effectPlayer = AudioPlayer();
  bool _soundEnabled = true;
  bool _initialized = false;

  // URLs de sonidos gratuitos (Mixkit - Creative Commons)
  static const Map<String, String> _soundUrls = {
    'correct': 'https://assets.mixkit.co/active_storage/sfx/2000/2000-preview.mp3',
    'wrong': 'https://assets.mixkit.co/active_storage/sfx/2955/2955-preview.mp3',
    'achievement': 'https://assets.mixkit.co/active_storage/sfx/1435/1435-preview.mp3',
    'lesson_complete': 'https://assets.mixkit.co/active_storage/sfx/2018/2018-preview.mp3',
    'lose_heart': 'https://assets.mixkit.co/active_storage/sfx/2001/2001-preview.mp3',
    'tap': 'https://assets.mixkit.co/active_storage/sfx/2568/2568-preview.mp3',
    'level_up': 'https://assets.mixkit.co/active_storage/sfx/1997/1997-preview.mp3',
    'streak': 'https://assets.mixkit.co/active_storage/sfx/2019/2019-preview.mp3',
    'tick': 'https://assets.mixkit.co/active_storage/sfx/2571/2571-preview.mp3',
    'game_over': 'https://assets.mixkit.co/active_storage/sfx/2020/2020-preview.mp3',
  };

  /// Inicializa el servicio de audio
  Future<void> init() async {
    if (_initialized) return;
    
    try {
      final prefs = await SharedPreferences.getInstance();
      _soundEnabled = prefs.getBool('soundEnabled') ?? true;
      
      // Configurar el player para efectos cortos
      await _effectPlayer.setReleaseMode(ReleaseMode.stop);
      await _effectPlayer.setVolume(0.5);
      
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

  /// Reproduce un sonido desde URL
  Future<void> _playSound(String soundKey) async {
    if (!_soundEnabled) return;
    
    final url = _soundUrls[soundKey];
    if (url == null) return;
    
    try {
      await _effectPlayer.stop();
      await _effectPlayer.play(UrlSource(url));
    } catch (e) {
      debugPrint('Error reproduciendo sonido: $e');
    }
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
    _effectPlayer.dispose();
  }
}
