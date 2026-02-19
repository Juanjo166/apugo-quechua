import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/foundation.dart';
import '../data/pronunciation_data.dart';

/// Servicio de pronunciación para Quechua
/// Sistema híbrido: TTS + guías fonéticas + preparado para audios reales
class PronunciationService {
  static final PronunciationService _instance = PronunciationService._internal();
  factory PronunciationService() => _instance;
  PronunciationService._internal();

  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;
  bool _isSpeaking = false;
  String _currentLanguage = 'es-ES';

  /// Lista de idiomas español preferidos (del más cercano al Quechua al menos)
  static const List<String> _spanishLanguages = [
    'es-PE',  // Español peruano (ideal para Quechua)
    'es-BO',  // Español boliviano
    'es-EC',  // Español ecuatoriano
    'es-CO',  // Español colombiano
    'es-MX',  // Español mexicano
    'es-AR',  // Español argentino
    'es-ES',  // Español de España
    'es',     // Español genérico
  ];

  /// Inicializa el servicio TTS
  Future<void> init() async {
    if (_isInitialized) return;

    try {
      // Obtener idiomas disponibles
      List<dynamic> availableLanguages = await _flutterTts.getLanguages;
      debugPrint('Idiomas TTS disponibles: $availableLanguages');
      
      // Buscar el mejor idioma español disponible
      bool languageSet = false;
      for (String lang in _spanishLanguages) {
        if (availableLanguages.contains(lang)) {
          var result = await _flutterTts.setLanguage(lang);
          if (result == 1) {
            _currentLanguage = lang;
            languageSet = true;
            debugPrint('TTS configurado con idioma: $lang');
            break;
          }
        }
      }
      
      // Si no encontró ninguno específico, buscar cualquier español
      if (!languageSet) {
        for (var lang in availableLanguages) {
          if (lang.toString().startsWith('es')) {
            var result = await _flutterTts.setLanguage(lang.toString());
            if (result == 1) {
              _currentLanguage = lang.toString();
              languageSet = true;
              debugPrint('TTS usando español alternativo: $lang');
              break;
            }
          }
        }
      }
      
      if (!languageSet) {
        debugPrint('ADVERTENCIA: No se encontró español, usando idioma por defecto');
      }

      await _flutterTts.setSpeechRate(0.4); // Velocidad lenta para aprendizaje
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);

      // Handlers
      _flutterTts.setStartHandler(() {
        _isSpeaking = true;
      });

      _flutterTts.setCompletionHandler(() {
        _isSpeaking = false;
      });

      _flutterTts.setErrorHandler((msg) {
        debugPrint('TTS Error: $msg');
        _isSpeaking = false;
      });

      _isInitialized = true;
      debugPrint('PronunciationService inicializado con: $_currentLanguage');
    } catch (e) {
      debugPrint('Error inicializando TTS: $e');
    }
  }

  /// Verifica si está hablando
  bool get isSpeaking => _isSpeaking;

  /// Pronuncia una palabra o frase en Quechua
  /// Usa la versión fonética para mejor aproximación
  Future<void> speak(String quechuaText) async {
    if (!_isInitialized) await init();
    if (_isSpeaking) await stop();

    // Buscar pronunciación fonética si existe
    final phoneticVersion = PronunciationData.getPhonetic(quechuaText);
    
    try {
      await _flutterTts.speak(phoneticVersion);
    } catch (e) {
      debugPrint('Error al pronunciar: $e');
    }
  }

  /// Pronuncia lentamente (para aprendizaje)
  Future<void> speakSlow(String quechuaText) async {
    if (!_isInitialized) await init();
    if (_isSpeaking) await stop();

    await _flutterTts.setSpeechRate(0.25); // Muy lento
    
    final phoneticVersion = PronunciationData.getPhonetic(quechuaText);
    
    try {
      await _flutterTts.speak(phoneticVersion);
      // Restaurar velocidad normal después
      await Future.delayed(const Duration(seconds: 3));
      await _flutterTts.setSpeechRate(0.4);
    } catch (e) {
      debugPrint('Error al pronunciar lento: $e');
    }
  }

  /// Detiene la reproducción
  Future<void> stop() async {
    try {
      await _flutterTts.stop();
      _isSpeaking = false;
    } catch (e) {
      debugPrint('Error al detener TTS: $e');
    }
  }

  /// Obtiene la guía fonética visual para mostrar al usuario
  String getPhoneticGuide(String quechuaText) {
    return PronunciationData.getPhoneticGuide(quechuaText);
  }

  /// Obtiene información de pronunciación completa
  Map<String, String>? getPronunciationInfo(String quechuaText) {
    return PronunciationData.getPronunciationInfo(quechuaText);
  }

  /// Libera recursos
  Future<void> dispose() async {
    await stop();
  }
}
