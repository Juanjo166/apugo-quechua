/// Datos de pronunciación para Quechua
/// Contiene guías fonéticas y versiones para TTS
class PronunciationData {
  /// Mapa de palabras Quechua a su información de pronunciación
  /// - 'phonetic': Versión para que TTS lea (español aproximado)
  /// - 'guide': Guía visual para el usuario
  /// - 'audio': URL de audio real (para futuro)
  static final Map<String, Map<String, String>> _pronunciations = {
    // ============ SALUDOS ============
    'Allinllachu': {
      'phonetic': 'a-yín-ya-chu',
      'guide': 'a-YEEN-ya-chu',
      'tip': 'La "ll" suena como "y"',
    },
    'Allinllanmi': {
      'phonetic': 'a-yín-yan-mi',
      'guide': 'a-YEEN-yan-mee',
      'tip': 'Acento en la segunda sílaba',
    },
    'Imaynallan': {
      'phonetic': 'i-máy-na-yan',
      'guide': 'ee-MAY-na-yan',
      'tip': 'Pregunta: ¿Cómo estás?',
    },
    'Tupananchikkama': {
      'phonetic': 'tu-pa-nan-chík-ka-ma',
      'guide': 'tu-pa-nan-CHEEK-ka-ma',
      'tip': 'Hasta que nos veamos',
    },
    'Añay': {
      'phonetic': 'a-ñáy',
      'guide': 'a-NYAY',
      'tip': 'La ñ como en español',
    },
    'Napaykullayki': {
      'phonetic': 'na-pay-ku-yáy-ki',
      'guide': 'na-pay-ku-YAY-kee',
      'tip': 'Saludo formal',
    },

    // ============ PRONOMBRES ============
    'Ñuqa': {
      'phonetic': 'ñó-ka',
      'guide': 'NYO-ka',
      'tip': 'Yo',
    },
    'Qam': {
      'phonetic': 'kam',
      'guide': 'kam',
      'tip': 'La Q suena como K fuerte',
    },
    'Pay': {
      'phonetic': 'pay',
      'guide': 'pay',
      'tip': 'Él/Ella',
    },
    'Ñuqanchik': {
      'phonetic': 'ño-kán-chik',
      'guide': 'nyo-KAN-cheek',
      'tip': 'Nosotros (inclusivo)',
    },

    // ============ FAMILIA ============
    'Tayta': {
      'phonetic': 'táy-ta',
      'guide': 'TAY-ta',
      'tip': 'Padre/Señor',
    },
    'Mama': {
      'phonetic': 'má-ma',
      'guide': 'MA-ma',
      'tip': 'Madre/Señora',
    },
    'Wawa': {
      'phonetic': 'wá-wa',
      'guide': 'WA-wa',
      'tip': 'Hijo/Bebé',
    },
    'Ayllu': {
      'phonetic': 'áy-yu',
      'guide': 'AY-yu',
      'tip': 'Familia/Comunidad',
    },
    'Wawqi': {
      'phonetic': 'wáw-ki',
      'guide': 'WAWK-ee',
      'tip': 'Hermano (de varón)',
    },
    'Ñaña': {
      'phonetic': 'ñá-ña',
      'guide': 'NYA-nya',
      'tip': 'Hermana (de mujer)',
    },
    'Pana': {
      'phonetic': 'pá-na',
      'guide': 'PA-na',
      'tip': 'Hermana (de varón)',
    },
    'Turi': {
      'phonetic': 'tú-ri',
      'guide': 'TU-ree',
      'tip': 'Hermano (de mujer)',
    },

    // ============ NÚMEROS ============
    'Huk': {
      'phonetic': 'juk',
      'guide': 'hook',
      'tip': 'Uno - H aspirada',
    },
    'Iskay': {
      'phonetic': 'ís-kay',
      'guide': 'EES-kay',
      'tip': 'Dos',
    },
    'Kimsa': {
      'phonetic': 'kím-sa',
      'guide': 'KEEM-sa',
      'tip': 'Tres',
    },
    'Tawa': {
      'phonetic': 'tá-wa',
      'guide': 'TA-wa',
      'tip': 'Cuatro',
    },
    'Pichqa': {
      'phonetic': 'pích-ka',
      'guide': 'PEECH-ka',
      'tip': 'Cinco - Q suena K',
    },
    'Suqta': {
      'phonetic': 'súk-ta',
      'guide': 'SOOK-ta',
      'tip': 'Seis',
    },
    'Qanchis': {
      'phonetic': 'kán-chis',
      'guide': 'KAN-chees',
      'tip': 'Siete',
    },
    'Pusaq': {
      'phonetic': 'pú-sak',
      'guide': 'PU-sak',
      'tip': 'Ocho',
    },
    'Isqun': {
      'phonetic': 'ís-kon',
      'guide': 'EES-kon',
      'tip': 'Nueve',
    },
    'Chunka': {
      'phonetic': 'chún-ka',
      'guide': 'CHUN-ka',
      'tip': 'Diez',
    },

    // ============ COLORES ============
    'Puka': {
      'phonetic': 'pú-ka',
      'guide': 'PU-ka',
      'tip': 'Rojo',
    },
    'Qillu': {
      'phonetic': 'kí-yu',
      'guide': 'KEE-yu',
      'tip': 'Amarillo',
    },
    'Qumir': {
      'phonetic': 'kú-mir',
      'guide': 'KU-meer',
      'tip': 'Verde',
    },
    'Anqas': {
      'phonetic': 'án-kas',
      'guide': 'AN-kas',
      'tip': 'Azul',
    },
    'Yana': {
      'phonetic': 'yá-na',
      'guide': 'YA-na',
      'tip': 'Negro',
    },
    'Yuraq': {
      'phonetic': 'yú-rak',
      'guide': 'YU-rak',
      'tip': 'Blanco',
    },

    // ============ ANIMALES ============
    'Llama': {
      'phonetic': 'yá-ma',
      'guide': 'YA-ma',
      'tip': 'La ll como y',
    },
    'Allqu': {
      'phonetic': 'áy-ko',
      'guide': 'AY-ko',
      'tip': 'Perro',
    },
    'Misi': {
      'phonetic': 'mí-si',
      'guide': 'MEE-see',
      'tip': 'Gato',
    },
    'Kuntur': {
      'phonetic': 'kún-tur',
      'guide': 'KUN-toor',
      'tip': 'Cóndor',
    },
    'Wallpa': {
      'phonetic': 'wáy-pa',
      'guide': 'WAY-pa',
      'tip': 'Gallina',
    },
    'Ukuku': {
      'phonetic': 'u-kú-ku',
      'guide': 'u-KU-ku',
      'tip': 'Oso andino',
    },

    // ============ NATURALEZA ============
    'Pachamama': {
      'phonetic': 'pa-cha-má-ma',
      'guide': 'pa-cha-MA-ma',
      'tip': 'Madre Tierra',
    },
    'Inti': {
      'phonetic': 'ín-ti',
      'guide': 'EEN-tee',
      'tip': 'Sol',
    },
    'Killa': {
      'phonetic': 'kí-ya',
      'guide': 'KEE-ya',
      'tip': 'Luna',
    },
    'Quyllur': {
      'phonetic': 'kóy-yur',
      'guide': 'KOY-yur',
      'tip': 'Estrella',
    },
    'Yaku': {
      'phonetic': 'yá-ku',
      'guide': 'YA-ku',
      'tip': 'Agua',
    },
    'Mayu': {
      'phonetic': 'má-yu',
      'guide': 'MA-yu',
      'tip': 'Río',
    },
    'Urqu': {
      'phonetic': 'úr-ko',
      'guide': 'UR-ko',
      'tip': 'Cerro/Montaña',
    },
    'Qucha': {
      'phonetic': 'kó-cha',
      'guide': 'KO-cha',
      'tip': 'Lago',
    },
    'Wayra': {
      'phonetic': 'wáy-ra',
      'guide': 'WAY-ra',
      'tip': 'Viento',
    },
    'Para': {
      'phonetic': 'pá-ra',
      'guide': 'PA-ra',
      'tip': 'Lluvia',
    },

    // ============ COMIDA ============
    'Mikhuna': {
      'phonetic': 'mi-jú-na',
      'guide': 'mee-HU-na',
      'tip': 'Comida - kh aspirado',
    },
    'Sara': {
      'phonetic': 'sá-ra',
      'guide': 'SA-ra',
      'tip': 'Maíz',
    },
    'Papa': {
      'phonetic': 'pá-pa',
      'guide': 'PA-pa',
      'tip': 'Papa/Patata',
    },
    "T'anta": {
      'phonetic': 'tán-ta',
      'guide': "T'AN-ta",
      'tip': "T' es explosiva",
    },
    'Chicha': {
      'phonetic': 'chí-cha',
      'guide': 'CHEE-cha',
      'tip': 'Bebida de maíz',
    },
    'Chupi': {
      'phonetic': 'chú-pi',
      'guide': 'CHU-pee',
      'tip': 'Sopa',
    },
    'Aycha': {
      'phonetic': 'áy-cha',
      'guide': 'AY-cha',
      'tip': 'Carne',
    },

    // ============ CASA Y LUGARES ============
    'Wasi': {
      'phonetic': 'wá-si',
      'guide': 'WA-see',
      'tip': 'Casa',
    },
    'Llaqta': {
      'phonetic': 'yák-ta',
      'guide': 'YAK-ta',
      'tip': 'Pueblo/Ciudad',
    },
    'Qhatu': {
      'phonetic': 'ká-tu',
      'guide': 'KA-tu',
      'tip': 'Mercado - Qh aspirado',
    },
    'Ñan': {
      'phonetic': 'ñan',
      'guide': 'nyan',
      'tip': 'Camino',
    },
    'Chakra': {
      'phonetic': 'chák-ra',
      'guide': 'CHAK-ra',
      'tip': 'Campo/Chacra',
    },

    // ============ VERBOS COMUNES ============
    'Rimay': {
      'phonetic': 'rí-may',
      'guide': 'REE-may',
      'tip': 'Hablar',
    },
    'Mikuy': {
      'phonetic': 'mí-kuy',
      'guide': 'MEE-kuy',
      'tip': 'Comer',
    },
    'Upyay': {
      'phonetic': 'úp-yay',
      'guide': 'UP-yay',
      'tip': 'Beber',
    },
    'Puriy': {
      'phonetic': 'pú-riy',
      'guide': 'PU-reey',
      'tip': 'Caminar/Viajar',
    },
    'Riy': {
      'phonetic': 'riy',
      'guide': 'reey',
      'tip': 'Ir',
    },
    'Hamuy': {
      'phonetic': 'já-muy',
      'guide': 'HA-muy',
      'tip': 'Venir',
    },
    'Tusuy': {
      'phonetic': 'tú-suy',
      'guide': 'TU-suy',
      'tip': 'Bailar',
    },
    'Takiy': {
      'phonetic': 'tá-kiy',
      'guide': 'TA-keey',
      'tip': 'Cantar',
    },
    'Yachay': {
      'phonetic': 'yá-chay',
      'guide': 'YA-chay',
      'tip': 'Saber/Aprender',
    },
    'Munay': {
      'phonetic': 'mú-nay',
      'guide': 'MU-nay',
      'tip': 'Querer/Amar',
    },
    'Rantiy': {
      'phonetic': 'rán-tiy',
      'guide': 'RAN-teey',
      'tip': 'Comprar',
    },
    'Qhatuy': {
      'phonetic': 'ká-tuy',
      'guide': 'KA-tuy',
      'tip': 'Vender',
    },

    // ============ EMOCIONES ============
    'Kusikuy': {
      'phonetic': 'ku-sí-kuy',
      'guide': 'ku-SEE-kuy',
      'tip': 'Alegría/Alegrarse',
    },
    'Llakikuy': {
      'phonetic': 'ya-kí-kuy',
      'guide': 'ya-KEE-kuy',
      'tip': 'Tristeza',
    },
    'Manchakuy': {
      'phonetic': 'man-chá-kuy',
      'guide': 'man-CHA-kuy',
      'tip': 'Tener miedo',
    },

    // ============ PREGUNTAS ============
    'Imataq': {
      'phonetic': 'i-má-tak',
      'guide': 'ee-MA-tak',
      'tip': '¿Qué es?',
    },
    'Pitaq': {
      'phonetic': 'pí-tak',
      'guide': 'PEE-tak',
      'tip': '¿Quién?',
    },
    'Maypitaq': {
      'phonetic': 'may-pí-tak',
      'guide': 'may-PEE-tak',
      'tip': '¿Dónde?',
    },
    'Hayk\'ataq': {
      'phonetic': 'jay-ká-tak',
      'guide': 'hay-KA-tak',
      'tip': '¿Cuánto?',
    },
    'Imaynataq': {
      'phonetic': 'i-may-ná-tak',
      'guide': 'ee-may-NA-tak',
      'tip': '¿Cómo?',
    },
    'Imaraykutaq': {
      'phonetic': 'i-ma-ray-kú-tak',
      'guide': 'ee-ma-ray-KU-tak',
      'tip': '¿Por qué?',
    },

    // ============ FRASES COMUNES ============
    'Ari': {
      'phonetic': 'á-ri',
      'guide': 'A-ree',
      'tip': 'Sí',
    },
    'Mana': {
      'phonetic': 'má-na',
      'guide': 'MA-na',
      'tip': 'No',
    },
    'Ama hina kaspa': {
      'phonetic': 'a-ma ji-na kás-pa',
      'guide': 'a-ma hee-na KAS-pa',
      'tip': 'Por favor',
    },
    'Mana yachanichu': {
      'phonetic': 'ma-na ya-chá-ni-chu',
      'guide': 'ma-na ya-CHA-nee-chu',
      'tip': 'No sé',
    },
    'Allin p\'unchay': {
      'phonetic': 'a-yín pún-chay',
      'guide': 'a-YEEN PUN-chay',
      'tip': 'Buen día',
    },

    // ============ COSMOS ============
    'Hanan Pacha': {
      'phonetic': 'já-nan pá-cha',
      'guide': 'HA-nan PA-cha',
      'tip': 'Mundo de arriba/Cielo',
    },
    'Kay Pacha': {
      'phonetic': 'kay pá-cha',
      'guide': 'kay PA-cha',
      'tip': 'Este mundo/Tierra',
    },
    'Ukhu Pacha': {
      'phonetic': 'ú-ju pá-cha',
      'guide': 'U-hu PA-cha',
      'tip': 'Mundo interior',
    },
    "K'uychi": {
      'phonetic': 'kúy-chi',
      'guide': "K'UY-chee",
      'tip': 'Arcoíris',
    },
    'Illapa': {
      'phonetic': 'i-yá-pa',
      'guide': 'ee-YA-pa',
      'tip': 'Rayo',
    },

    // ============ FIESTAS ============
    'Raymi': {
      'phonetic': 'ráy-mi',
      'guide': 'RAY-mee',
      'tip': 'Fiesta',
    },
    'Inti Raymi': {
      'phonetic': 'ín-ti ráy-mi',
      'guide': 'EEN-tee RAY-mee',
      'tip': 'Fiesta del Sol',
    },
    'Killa Raymi': {
      'phonetic': 'kí-ya ráy-mi',
      'guide': 'KEE-ya RAY-mee',
      'tip': 'Fiesta de la Luna',
    },

    // ============ SALUD ============
    'Qhali kay': {
      'phonetic': 'ká-li kay',
      'guide': 'KA-lee kay',
      'tip': 'Salud/Estar sano',
    },
    'Unquy': {
      'phonetic': 'ún-kuy',
      'guide': 'UN-kuy',
      'tip': 'Enfermedad',
    },
    'Hampi': {
      'phonetic': 'jám-pi',
      'guide': 'HAM-pee',
      'tip': 'Medicina',
    },
    'Hampikamayuq': {
      'phonetic': 'jam-pi-ka-má-yok',
      'guide': 'ham-pee-ka-MA-yok',
      'tip': 'Doctor/Curandero',
    },
  };

  /// Obtiene la versión fonética para TTS
  static String getPhonetic(String quechuaText) {
    // Buscar coincidencia exacta
    if (_pronunciations.containsKey(quechuaText)) {
      return _pronunciations[quechuaText]!['phonetic'] ?? quechuaText;
    }

    // Buscar palabras individuales en el texto
    String result = quechuaText;
    _pronunciations.forEach((word, data) {
      if (quechuaText.contains(word)) {
        result = result.replaceAll(word, data['phonetic'] ?? word);
      }
    });

    // Si no encontramos, aplicar reglas generales de pronunciación
    if (result == quechuaText) {
      result = _applyGeneralRules(quechuaText);
    }

    return result;
  }

  /// Obtiene la guía fonética visual
  static String getPhoneticGuide(String quechuaText) {
    if (_pronunciations.containsKey(quechuaText)) {
      return _pronunciations[quechuaText]!['guide'] ?? quechuaText;
    }

    // Intentar construir guía para palabras compuestas
    final words = quechuaText.split(' ');
    final guides = words.map((word) {
      if (_pronunciations.containsKey(word)) {
        return _pronunciations[word]!['guide'] ?? word;
      }
      return _generateGuide(word);
    });

    return guides.join(' ');
  }

  /// Obtiene información completa de pronunciación
  static Map<String, String>? getPronunciationInfo(String quechuaText) {
    return _pronunciations[quechuaText];
  }

  /// Aplica reglas generales de pronunciación Quechua
  static String _applyGeneralRules(String text) {
    return text
        .replaceAll('ll', 'y') // ll → y
        .replaceAll('ñ', 'ñ') // mantener ñ
        .replaceAll('q', 'k') // q → k (aproximación)
        .replaceAll('Q', 'K')
        .replaceAll("'", '') // remover glotal para TTS
        .replaceAll('kh', 'k') // aspiradas → simples
        .replaceAll('ph', 'p')
        .replaceAll('th', 't')
        .replaceAll('chh', 'ch');
  }

  /// Genera una guía fonética básica
  static String _generateGuide(String word) {
    // Transformaciones básicas para guía visual
    return word
        .replaceAll('ll', 'y')
        .replaceAll('q', 'k')
        .replaceAll('Q', 'K')
        .toUpperCase();
  }

  /// Lista de todas las palabras con pronunciación disponible
  static List<String> get availableWords => _pronunciations.keys.toList();

  /// Verifica si una palabra tiene pronunciación
  static bool hasPronunciation(String word) => _pronunciations.containsKey(word);
}
