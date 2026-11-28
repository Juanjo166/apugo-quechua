/// Modelo y datos de las lecciones de Quechua
library;

import 'dart:math';

class LessonData {
  /// Lista de metadatos de todas las lecciones
  static final List<Map<String, dynamic>> lessons = [
    // UNIDAD 1 - Básico
    {
      'id': 1,
      'title': 'Saludos',
      'subtitle': 'Napaykuna',
      'icon': '👋',
      'unit': 1
    },
    {
      'id': 2,
      'title': 'Familia',
      'subtitle': 'Ayllu',
      'icon': '👨‍👩‍👧‍👦',
      'unit': 1
    },
    {'id': 3, 'title': 'Números', 'subtitle': 'Yupay', 'icon': '🔢', 'unit': 1},
    {
      'id': 4,
      'title': 'Colores',
      'subtitle': "Llimpi",
      'icon': '🎨',
      'unit': 1
    },
    {
      'id': 5,
      'title': 'Animales',
      'subtitle': 'Uywakuna',
      'icon': '🦙',
      'unit': 1
    },
    {
      'id': 6,
      'title': 'Comida',
      'subtitle': 'Mikhuna',
      'icon': '🍲',
      'unit': 1
    },
    {
      'id': 7,
      'title': 'Naturaleza',
      'subtitle': 'Pachamama',
      'icon': '🌿',
      'unit': 1
    },
    {
      'id': 8,
      'title': 'Cuerpo',
      'subtitle': 'Ukhunchik',
      'icon': '🫀',
      'unit': 1
    },
    {'id': 9, 'title': 'Casa', 'subtitle': 'Wasi', 'icon': '🏠', 'unit': 1},
    {'id': 10, 'title': 'Verbos', 'subtitle': 'Ruray', 'icon': '🏃', 'unit': 1},
    {'id': 11, 'title': 'Tiempo', 'subtitle': 'Pacha', 'icon': '⏰', 'unit': 1},
    {
      'id': 12,
      'title': 'Lugares',
      'subtitle': 'Llaqta',
      'icon': '📍',
      'unit': 1
    },
    // UNIDAD 2 - Intermedio
    {
      'id': 13,
      'title': 'Pronombres',
      'subtitle': 'Sutikuna',
      'icon': '👤',
      'unit': 2
    },
    {
      'id': 14,
      'title': 'Adjetivos',
      'subtitle': 'Imayna',
      'icon': '✨',
      'unit': 2
    },
    {
      'id': 15,
      'title': 'Preguntas',
      'subtitle': 'Tapuykuna',
      'icon': '❓',
      'unit': 2
    },
    {
      'id': 16,
      'title': 'Emociones',
      'subtitle': 'Sunqu',
      'icon': '😊',
      'unit': 2
    },
    {'id': 17, 'title': 'Clima', 'subtitle': 'Pacha', 'icon': '🌤️', 'unit': 2},
    {'id': 18, 'title': 'Ropa', 'subtitle': "P'acha", 'icon': '👕', 'unit': 2},
    {
      'id': 19,
      'title': 'Trabajo',
      'subtitle': 'Llank\'ay',
      'icon': '💼',
      'unit': 2
    },
    {'id': 20, 'title': 'Viajes', 'subtitle': 'Puriy', 'icon': '🧳', 'unit': 2},
    // UNIDAD 3 - Avanzado
    {
      'id': 21,
      'title': 'Mercado',
      'subtitle': 'Qhatu',
      'icon': '🛒',
      'unit': 3
    },
    {
      'id': 22,
      'title': 'Salud',
      'subtitle': 'Qhali kay',
      'icon': '🏥',
      'unit': 3
    },
    {
      'id': 23,
      'title': 'Fiestas',
      'subtitle': 'Raymi',
      'icon': '🎉',
      'unit': 3
    },
    {
      'id': 24,
      'title': 'Direcciones',
      'subtitle': 'Ñan',
      'icon': '🧭',
      'unit': 3
    },
    {
      'id': 25,
      'title': 'Agricultura',
      'subtitle': 'Tarpuy',
      'icon': '🌾',
      'unit': 3
    },
    {'id': 26, 'title': 'Música', 'subtitle': 'Takiy', 'icon': '🎵', 'unit': 3},
    {
      'id': 27,
      'title': 'Historias',
      'subtitle': 'Willakuy',
      'icon': '📖',
      'unit': 3
    },
    {
      'id': 28,
      'title': 'Cosmos',
      'subtitle': 'Hanan Pacha',
      'icon': '🌟',
      'unit': 3
    },
    // UNIDAD 4 - Conversacional
    {
      'id': 29,
      'title': 'En el Bus',
      'subtitle': 'Antawa',
      'icon': '🚌',
      'unit': 4
    },
    {
      'id': 30,
      'title': 'Restaurante',
      'subtitle': 'Mikhuy wasi',
      'icon': '🍽️',
      'unit': 4
    },
  ];

  /// Obtiene el título de una lección por su número
  static String getLessonTitle(int lessonNumber) {
    final lesson = lessons.firstWhere(
      (l) => l['id'] == lessonNumber,
      orElse: () => {'title': 'Lección $lessonNumber'},
    );
    return lesson['title'] as String;
  }

  static bool isCourseLessonNumber(int lessonNumber) {
    return lessons.any((lesson) => lesson['id'] == lessonNumber);
  }

  /// Mezcla las opciones de cada pregunta para que la respuesta correcta no siempre esté en la misma posición
  static List<Map<String, dynamic>> _shuffleOptions(
      List<Map<String, dynamic>> questions) {
    final random = Random();
    return questions.map((q) {
      final newQ = Map<String, dynamic>.from(q);
      if (newQ['type'] == 'sentence' &&
          newQ['words'] == null &&
          newQ['options'] != null) {
        newQ['words'] = List<String>.from(newQ['options']);
      }
      if (newQ['options'] != null) {
        final options = List<String>.from(newQ['options']);
        options.shuffle(random);
        newQ['options'] = options;
      }
      return newQ;
    }).toList();
  }

  static List<String> getSentenceWords(Map<String, dynamic> question) {
    final rawWords = question['words'];
    if (rawWords is List) {
      return List<String>.from(rawWords);
    }

    final rawOptions = question['options'];
    if (rawOptions is List) {
      return List<String>.from(rawOptions);
    }

    return const [];
  }

  static List<Map<String, dynamic>> getQuestions(int lessonNumber) {
    List<Map<String, dynamic>> questions;
    switch (lessonNumber) {
      case 1: // Napaykuna (Saludos)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Hola"?',
            'options': ['Napaykullayki', 'Tupananchiskama', 'Sulpayki'],
            'correct': 'Napaykullayki',
            'image': '👋'
          },
          {
            'type': 'match',
            'question': 'Traduce "Allinllachu"',
            'options': ['¿Estás bien?', 'Chau', 'Gracias'],
            'correct': '¿Estás bien?',
            'image': '😊'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Buenos días"',
            'words': ['punchaw', 'Allin'],
            'correct': 'Allin punchaw',
            'image': '🌅'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Gracias"?',
            'options': ['Sulpayki', 'Ama', 'Arí'],
            'correct': 'Sulpayki',
            'image': '🙏'
          },
          {
            'type': 'match',
            'question': 'Traduce "Tupananchiskama"',
            'options': ['Hasta luego', 'Hola', 'Por favor'],
            'correct': 'Hasta luego',
            'image': '👋'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Buenas noches"',
            'words': ['tuta', 'Allin'],
            'correct': 'Allin tuta',
            'image': '🌙'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Por favor"?',
            'options': ['Allichu', 'Arí', 'Mañayki'],
            'correct': 'Allichu',
            'image': '🙏'
          },
          {
            'type': 'fill',
            'question': 'Completa: "Allin __" (Buenas tardes)',
            'hint': 'Tarde',
            'options': ['sukha', 'punchaw', 'tuta'],
            'correct': 'sukha',
            'image': '🌇'
          },
        ];

      case 2: // Ayllu (Familia)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Madre?',
            'options': ['Mama', 'Tayta', 'Wawqi'],
            'correct': 'Mama',
            'image': '👩'
          },
          {
            'type': 'multiple',
            'question': '¿Padre?',
            'options': ['Tayta', 'Mama', 'Pana'],
            'correct': 'Tayta',
            'image': '👨'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Mi padre"',
            'words': ['Taytay', 'Ñuqa'],
            'correct': 'Ñuqa Taytay',
            'image': '👴'
          },
          {
            'type': 'match',
            'question': 'Traduce "Wawqi"',
            'options': ['Hermano', 'Hermana', 'Primo'],
            'correct': 'Hermano',
            'image': '👦'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Hermana"?',
            'options': ['Pana', 'Wawqi', 'Ñaña'],
            'correct': 'Pana',
            'image': '👧'
          },
          {
            'type': 'match',
            'question': 'Traduce "Wawa"',
            'options': ['Bebé/Hijo', 'Abuelo', 'Tío'],
            'correct': 'Bebé/Hijo',
            'image': '👶'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Mi madre"',
            'words': ['Mamay', 'Ñuqa'],
            'correct': 'Ñuqa Mamay',
            'image': '👩'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Abuelo"?',
            'options': ['Hatun tayta', 'Wawqi', 'Turi'],
            'correct': 'Hatun tayta',
            'image': '👴'
          },
        ];

      case 3: // Yupana (Números)
        questions = [
          {
            'type': 'match',
            'question': '¿Qué número es "Iskay"?',
            'options': ['1', '2', '3'],
            'correct': '2',
            'image': '2️⃣'
          },
          {
            'type': 'match',
            'question': '¿Qué número es "Tawa"?',
            'options': ['4', '5', '8'],
            'correct': '4',
            'image': '4️⃣'
          },
          {
            'type': 'fill',
            'question': 'Completa: "__, Iskay, Kimsa"',
            'hint': 'Uno',
            'options': ['Huk', 'Pichqa', 'Chunka'],
            'correct': 'Huk',
            'image': '🔢'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Cinco"?',
            'options': ['Pichqa', 'Suqta', 'Qanchis'],
            'correct': 'Pichqa',
            'image': '5️⃣'
          },
          {
            'type': 'match',
            'question': '¿Qué número es "Chunka"?',
            'options': ['10', '100', '20'],
            'correct': '10',
            'image': '🔟'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Tres"?',
            'options': ['Kimsa', 'Iskay', 'Tawa'],
            'correct': 'Kimsa',
            'image': '3️⃣'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Doce" (10 + 2)',
            'words': ['iskayniyuq', 'Chunka'],
            'correct': 'Chunka iskayniyuq',
            'image': '1️⃣2️⃣'
          },
          {
            'type': 'fill',
            'question': 'Completa: "Suqta, Qanchis, __"',
            'hint': 'Ocho',
            'options': ['Pusaq', 'Isqun', 'Pichqa'],
            'correct': 'Pusaq',
            'image': '8️⃣'
          },
        ];

      case 4: // Llimpikuna (Colores)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Rojo"?',
            'options': ['Puka', 'Anqas', 'Q\'ellu'],
            'correct': 'Puka',
            'image': '🔴'
          },
          {
            'type': 'match',
            'question': '¿Qué color es "Anqas"?',
            'options': ['Azul', 'Verde', 'Negro'],
            'correct': 'Azul',
            'image': '🔵'
          },
          {
            'type': 'match',
            'question': '¿Qué color es "Q\'ellu"?',
            'options': ['Amarillo', 'Blanco', 'Rojo'],
            'correct': 'Amarillo',
            'image': '🟡'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Flor roja"',
            'words': ['t\'ika', 'Puka'],
            'correct': 'Puka t\'ika',
            'image': '🌹'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Negro"?',
            'options': ['Yana', 'Yuraq', 'Puka'],
            'correct': 'Yana',
            'image': '⚫'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Blanco"?',
            'options': ['Yuraq', 'Yana', 'Qumir'],
            'correct': 'Yuraq',
            'image': '⚪'
          },
          {
            'type': 'match',
            'question': '¿Qué color es "Qumir"?',
            'options': ['Verde', 'Morado', 'Naranja'],
            'correct': 'Verde',
            'image': '🟢'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Perro negro"',
            'words': ['allqu', 'Yana'],
            'correct': 'Yana allqu',
            'image': '🐕‍🦺'
          },
        ];

      case 5: // Uywakuna (Animales)
        questions = [
          {
            'type': 'match',
            'question': 'Traduce "Allqu"',
            'options': ['Perro', 'Gato', 'Cuy'],
            'correct': 'Perro',
            'image': '🐶'
          },
          {
            'type': 'match',
            'question': 'Traduce "Misi"',
            'options': ['Gato', 'Gallina', 'Vaca'],
            'correct': 'Gato',
            'image': '🐱'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Gallina"?',
            'options': ['Wallpa', 'Allqu', 'Kuntur'],
            'correct': 'Wallpa',
            'image': '🐔'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Gato negro"',
            'words': ['misi', 'Yana'],
            'correct': 'Yana misi',
            'image': '🐈‍⬛'
          },
          {
            'type': 'fill',
            'question': 'Completa: "Huk __" (Un cuy)',
            'hint': 'Cuy',
            'options': ['quwi', 'misi', 'allqu'],
            'correct': 'quwi',
            'image': '🐹'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Llama"?',
            'options': ['Llama', 'Alpaka', 'Wik\'uña'],
            'correct': 'Llama',
            'image': '🦙'
          },
          {
            'type': 'match',
            'question': 'Traduce "Kuntur"',
            'options': ['Cóndor', 'Águila', 'Pájaro'],
            'correct': 'Cóndor',
            'image': '🦅'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Pez"?',
            'options': ['Challwa', 'Hanp\'atu', 'Mach\'aqway'],
            'correct': 'Challwa',
            'image': '🐟'
          },
        ];

      case 6: // Mikuna (Comida)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Qué es "T\'anta"?',
            'options': ['Pan', 'Agua', 'Maíz'],
            'correct': 'Pan',
            'image': '🍞'
          },
          {
            'type': 'match',
            'question': 'Traduce "Yaku"',
            'options': ['Agua', 'Leche', 'Sopa'],
            'correct': 'Agua',
            'image': '💧'
          },
          {
            'type': 'match',
            'question': 'Traduce "Papa"',
            'options': ['Papa', 'Carne', 'Sal'],
            'correct': 'Papa',
            'image': '🥔'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Comer pan"',
            'words': ['mikuy', 'T\'anta'],
            'correct': 'T\'anta mikuy',
            'image': '🥪'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Carne"?',
            'options': ['Aycha', 'Sara', 'Kachi'],
            'correct': 'Aycha',
            'image': '🥩'
          },
          {
            'type': 'multiple',
            'question': '¿Qué es "Sara"?',
            'options': ['Maíz', 'Arroz', 'Trigo'],
            'correct': 'Maíz',
            'image': '🌽'
          },
          {
            'type': 'match',
            'question': 'Traduce "Kachi"',
            'options': ['Sal', 'Azúcar', 'Pimienta'],
            'correct': 'Sal',
            'image': '🧂'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Beber agua"',
            'words': ['upyay', 'Yaku'],
            'correct': 'Yaku upyay',
            'image': '🚰'
          },
        ];

      case 7: // Pachamama (Naturaleza)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Sol"?',
            'options': ['Inti', 'Killa', 'Quyllur'],
            'correct': 'Inti',
            'image': '☀️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Killa"',
            'options': ['Luna', 'Estrella', 'Nube'],
            'correct': 'Luna',
            'image': '🌙'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Montaña"?',
            'options': ['Urqu', 'Mayu', 'Qucha'],
            'correct': 'Urqu',
            'image': '🏔️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Mayu"',
            'options': ['Río', 'Lago', 'Mar'],
            'correct': 'Río',
            'image': '🏞️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Montaña grande"',
            'words': ['urqu', 'Hatun'],
            'correct': 'Hatun urqu',
            'image': '🗻'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Árbol"?',
            'options': ['Mallki', 'T\'ika', 'Qura'],
            'correct': 'Mallki',
            'image': '🌳'
          },
          {
            'type': 'match',
            'question': 'Traduce "Qucha"',
            'options': ['Lago', 'Cielo', 'Tierra'],
            'correct': 'Lago',
            'image': '🏊'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Lluvia"?',
            'options': ['Para', 'Wayra', 'Riti'],
            'correct': 'Para',
            'image': '🌧️'
          },
        ];

      case 8: // Ukhunchik (Cuerpo)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Cabeza"?',
            'options': ['Uma', 'Maki', 'Chaki'],
            'correct': 'Uma',
            'image': '🗣️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Maki"',
            'options': ['Mano', 'Pie', 'Ojo'],
            'correct': 'Mano',
            'image': '✋'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Pie"?',
            'options': ['Chaki', 'Rinri', 'Sinqa'],
            'correct': 'Chaki',
            'image': '🦶'
          },
          {
            'type': 'match',
            'question': 'Traduce "Ñawi"',
            'options': ['Ojo', 'Oreja', 'Boca'],
            'correct': 'Ojo',
            'image': '👁️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Mi mano"',
            'words': ['makiy', 'Ñuqa'],
            'correct': 'Ñuqa makiy',
            'image': '🤚'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Corazón"?',
            'options': ['Sunqu', 'Wiksa', 'Kunka'],
            'correct': 'Sunqu',
            'image': '❤️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Rinri"',
            'options': ['Oreja', 'Nariz', 'Diente'],
            'correct': 'Oreja',
            'image': '👂'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Boca"?',
            'options': ['Simi', 'Ñawi', 'Uma'],
            'correct': 'Simi',
            'image': '👄'
          },
        ];

      case 9: // Wasi (Casa)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Casa"?',
            'options': ['Wasi', 'Punku', 'Pirqa'],
            'correct': 'Wasi',
            'image': '🏠'
          },
          {
            'type': 'match',
            'question': 'Traduce "Punku"',
            'options': ['Puerta', 'Ventana', 'Techo'],
            'correct': 'Puerta',
            'image': '🚪'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Ventana"?',
            'options': ['Tuqu', 'Pirqa', 'Pata'],
            'correct': 'Tuqu',
            'image': '🪟'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Mi casa"',
            'words': ['wasiy', 'Ñuqa'],
            'correct': 'Ñuqa wasiy',
            'image': '🏡'
          },
          {
            'type': 'match',
            'question': 'Traduce "Pirqa"',
            'options': ['Pared', 'Piso', 'Cocina'],
            'correct': 'Pared',
            'image': '🧱'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Cocina"?',
            'options': ['Quncha', 'Puñuna', 'Pukllana'],
            'correct': 'Quncha',
            'image': '🍳'
          },
          {
            'type': 'match',
            'question': 'Traduce "Puñuna"',
            'options': ['Dormitorio', 'Baño', 'Sala'],
            'correct': 'Dormitorio',
            'image': '🛏️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Casa grande"',
            'words': ['wasi', 'Hatun'],
            'correct': 'Hatun wasi',
            'image': '🏰'
          },
        ];

      case 10: // Ruray (Verbos)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Comer"?',
            'options': ['Mikuy', 'Upyay', 'Puñuy'],
            'correct': 'Mikuy',
            'image': '🍽️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Upyay"',
            'options': ['Beber', 'Correr', 'Saltar'],
            'correct': 'Beber',
            'image': '🥤'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Dormir"?',
            'options': ['Puñuy', 'Rikuy', 'Rimay'],
            'correct': 'Puñuy',
            'image': '😴'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Yo como"',
            'words': ['mikuni', 'Ñuqa'],
            'correct': 'Ñuqa mikuni',
            'image': '🍴'
          },
          {
            'type': 'match',
            'question': 'Traduce "Puriy"',
            'options': ['Caminar', 'Volar', 'Nadar'],
            'correct': 'Caminar',
            'image': '🚶'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Hablar"?',
            'options': ['Rimay', 'Uyariy', 'Qaway'],
            'correct': 'Rimay',
            'image': '🗣️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Rikuy"',
            'options': ['Ver', 'Oír', 'Oler'],
            'correct': 'Ver',
            'image': '👀'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Tú hablas"',
            'words': ['rimanki', 'Qam'],
            'correct': 'Qam rimanki',
            'image': '💬'
          },
        ];

      case 11: // Pacha (Tiempo)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Hoy"?',
            'options': ['Kunan', 'Qayna', 'Paqarin'],
            'correct': 'Kunan',
            'image': '📅'
          },
          {
            'type': 'match',
            'question': 'Traduce "Qayna"',
            'options': ['Ayer', 'Mañana', 'Ahora'],
            'correct': 'Ayer',
            'image': '⬅️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Mañana"?',
            'options': ['Paqarin', 'Kunan', 'Mincha'],
            'correct': 'Paqarin',
            'image': '➡️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Ahora mismo"',
            'words': ['pacha', 'Kunan'],
            'correct': 'Kunan pacha',
            'image': '⏰'
          },
          {
            'type': 'match',
            'question': 'Traduce "Tutamanta"',
            'options': ['En la mañana', 'En la noche', 'En la tarde'],
            'correct': 'En la mañana',
            'image': '🌅'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Siempre"?',
            'options': ['Wiñay', 'Mana', 'Icha'],
            'correct': 'Wiñay',
            'image': '♾️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Ch\'isi"',
            'options': ['Tarde/Noche', 'Mediodía', 'Amanecer'],
            'correct': 'Tarde/Noche',
            'image': '🌆'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Semana"?',
            'options': ['Simana', 'Killa', 'Wata'],
            'correct': 'Simana',
            'image': '📆'
          },
        ];

      case 12: // Llaqta (Lugares)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Pueblo/Ciudad"?',
            'options': ['Llaqta', 'Ñan', 'Plaza'],
            'correct': 'Llaqta',
            'image': '🏘️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Ñan"',
            'options': ['Camino', 'Puente', 'Plaza'],
            'correct': 'Camino',
            'image': '🛤️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Mercado"?',
            'options': ['Qhatu', 'Yachay wasi', 'Hampina wasi'],
            'correct': 'Qhatu',
            'image': '🏪'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Escuela" (Casa de aprender)',
            'words': ['wasi', 'Yachay'],
            'correct': 'Yachay wasi',
            'image': '🏫'
          },
          {
            'type': 'match',
            'question': 'Traduce "Hampina wasi"',
            'options': ['Hospital', 'Iglesia', 'Banco'],
            'correct': 'Hospital',
            'image': '🏥'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Plaza"?',
            'options': ['Plasa', 'Pampa', 'Pata'],
            'correct': 'Plasa',
            'image': '🏛️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Chaka"',
            'options': ['Puente', 'Torre', 'Estadio'],
            'correct': 'Puente',
            'image': '🌉'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Mi pueblo"',
            'words': ['llaqtay', 'Ñuqa'],
            'correct': 'Ñuqa llaqtay',
            'image': '🏡'
          },
        ];

      // ==================== UNIDAD 2 - INTERMEDIO ====================

      case 13: // Sutikuna (Pronombres)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Yo"?',
            'options': ['Ñuqa', 'Qam', 'Pay'],
            'correct': 'Ñuqa',
            'image': '👤'
          },
          {
            'type': 'match',
            'question': 'Traduce "Qam"',
            'options': ['Tú', 'Él/Ella', 'Nosotros'],
            'correct': 'Tú',
            'image': '👉'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Él/Ella"?',
            'options': ['Pay', 'Ñuqa', 'Qam'],
            'correct': 'Pay',
            'image': '👤'
          },
          {
            'type': 'match',
            'question': 'Traduce "Ñuqanchik"',
            'options': ['Nosotros (inclusivo)', 'Ustedes', 'Ellos'],
            'correct': 'Nosotros (inclusivo)',
            'image': '👥'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Yo y tú"',
            'words': ['qamwan', 'Ñuqa'],
            'correct': 'Ñuqa qamwan',
            'image': '🤝'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Ustedes"?',
            'options': ['Qamkuna', 'Paykuna', 'Ñuqayku'],
            'correct': 'Qamkuna',
            'image': '👥'
          },
          {
            'type': 'match',
            'question': 'Traduce "Paykuna"',
            'options': ['Ellos/Ellas', 'Nosotros', 'Ustedes'],
            'correct': 'Ellos/Ellas',
            'image': '👥'
          },
          {
            'type': 'multiple',
            'question': '"-kuna" indica:',
            'options': ['Plural', 'Posesión', 'Pregunta'],
            'correct': 'Plural',
            'image': '📚'
          },
        ];

      case 14: // Imayna (Adjetivos)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Grande"?',
            'options': ['Hatun', 'Huch\'uy', 'Allin'],
            'correct': 'Hatun',
            'image': '🐘'
          },
          {
            'type': 'match',
            'question': 'Traduce "Huch\'uy"',
            'options': ['Pequeño', 'Largo', 'Corto'],
            'correct': 'Pequeño',
            'image': '🐜'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Bonito"?',
            'options': ['Sumaq', 'Millay', 'Sinchi'],
            'correct': 'Sumaq',
            'image': '🌸'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Casa grande"',
            'words': ['wasi', 'Hatun'],
            'correct': 'Hatun wasi',
            'image': '🏰'
          },
          {
            'type': 'match',
            'question': 'Traduce "Sinchi"',
            'options': ['Fuerte', 'Débil', 'Lento'],
            'correct': 'Fuerte',
            'image': '💪'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Nuevo"?',
            'options': ['Musuq', 'Mawk\'a', 'Llamp\'u'],
            'correct': 'Musuq',
            'image': '✨'
          },
          {
            'type': 'match',
            'question': 'Traduce "Mawk\'a"',
            'options': ['Viejo', 'Joven', 'Alto'],
            'correct': 'Viejo',
            'image': '📜'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Perro pequeño"',
            'words': ['allqu', 'Huch\'uy'],
            'correct': 'Huch\'uy allqu',
            'image': '🐕'
          },
        ];

      case 15: // Tapuykuna (Preguntas)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "¿Qué?"',
            'options': ['Ima', 'Pi', 'Maypi'],
            'correct': 'Ima',
            'image': '❓'
          },
          {
            'type': 'match',
            'question': 'Traduce "Pi"',
            'options': ['¿Quién?', '¿Dónde?', '¿Cuándo?'],
            'correct': '¿Quién?',
            'image': '🤔'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "¿Dónde?"',
            'options': ['Maypi', 'Hayk\'a', 'Imayna'],
            'correct': 'Maypi',
            'image': '📍'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "¿Qué es esto?"',
            'words': ['kay', 'Ima'],
            'correct': 'Ima kay',
            'image': '👆'
          },
          {
            'type': 'match',
            'question': 'Traduce "Hayk\'a"',
            'options': ['¿Cuánto?', '¿Por qué?', '¿Cómo?'],
            'correct': '¿Cuánto?',
            'image': '🔢'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "¿Cómo?"',
            'options': ['Imayna', 'Ima', 'Imapaq'],
            'correct': 'Imayna',
            'image': '🤷'
          },
          {
            'type': 'match',
            'question': 'Traduce "Imapaq"',
            'options': ['¿Para qué?', '¿Con qué?', '¿Sin qué?'],
            'correct': '¿Para qué?',
            'image': '🎯'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "¿Quién eres?"',
            'words': ['kanki', 'Pi'],
            'correct': 'Pi kanki',
            'image': '👤'
          },
        ];

      case 16: // Sunqu (Emociones)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Feliz"?',
            'options': ['Kusisqa', 'Llakisqa', 'Piñasqa'],
            'correct': 'Kusisqa',
            'image': '😊'
          },
          {
            'type': 'match',
            'question': 'Traduce "Llakisqa"',
            'options': ['Triste', 'Enojado', 'Asustado'],
            'correct': 'Triste',
            'image': '😢'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Enojado"?',
            'options': ['Piñasqa', 'Kusisqa', 'Manchasqa'],
            'correct': 'Piñasqa',
            'image': '😠'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Estoy feliz"',
            'words': ['kusisqa', 'kani', 'Ñuqa'],
            'correct': 'Ñuqa kusisqa kani',
            'image': '😄'
          },
          {
            'type': 'match',
            'question': 'Traduce "Manchasqa"',
            'options': ['Asustado', 'Cansado', 'Aburrido'],
            'correct': 'Asustado',
            'image': '😨'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Cansado"?',
            'options': ['Sayk\'usqa', 'Yarqasqa', 'Ch\'akisqa'],
            'correct': 'Sayk\'usqa',
            'image': '😴'
          },
          {
            'type': 'match',
            'question': 'Traduce "Yarqasqa"',
            'options': ['Hambriento', 'Sediento', 'Enfermo'],
            'correct': 'Hambriento',
            'image': '🍽️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Amor"?',
            'options': ['Munay', 'Chiqniy', 'Llakiy'],
            'correct': 'Munay',
            'image': '❤️'
          },
        ];

      case 17: // Pacha (Clima)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Hace sol"?',
            'options': ['Inti lluqsin', 'Para chayamun', 'Wayra purin'],
            'correct': 'Inti lluqsin',
            'image': '☀️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Para"',
            'options': ['Lluvia', 'Nieve', 'Viento'],
            'correct': 'Lluvia',
            'image': '🌧️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Nieve"?',
            'options': ['Riti', 'Rit\'i', 'Para'],
            'correct': 'Riti',
            'image': '❄️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Está lloviendo"',
            'words': ['chayamun', 'Para'],
            'correct': 'Para chayamun',
            'image': '🌧️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Wayra"',
            'options': ['Viento', 'Nube', 'Trueno'],
            'correct': 'Viento',
            'image': '💨'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Nube"?',
            'options': ['Phuyu', 'Illapa', 'Q\'uñi'],
            'correct': 'Phuyu',
            'image': '☁️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Q\'uñi"',
            'options': ['Caliente', 'Frío', 'Húmedo'],
            'correct': 'Caliente',
            'image': '🌡️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Frío"?',
            'options': ['Chiri', 'Q\'uñi', 'Rupay'],
            'correct': 'Chiri',
            'image': '🥶'
          },
        ];

      case 18: // P'acha (Ropa)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Ropa"?',
            'options': ['P\'acha', 'Chumpi', 'Lliqlla'],
            'correct': 'P\'acha',
            'image': '👕'
          },
          {
            'type': 'match',
            'question': 'Traduce "Chullo"',
            'options': ['Gorro andino', 'Zapato', 'Pantalón'],
            'correct': 'Gorro andino',
            'image': '🧢'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Zapato"?',
            'options': ['Usut\'a', 'Chumpi', 'Unku'],
            'correct': 'Usut\'a',
            'image': '👟'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Ropa roja"',
            'words': ['p\'acha', 'Puka'],
            'correct': 'Puka p\'acha',
            'image': '👚'
          },
          {
            'type': 'match',
            'question': 'Traduce "Lliqlla"',
            'options': ['Manta/Chal', 'Camisa', 'Falda'],
            'correct': 'Manta/Chal',
            'image': '🧣'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Cinturón"?',
            'options': ['Chumpi', 'Wara', 'Unku'],
            'correct': 'Chumpi',
            'image': '👔'
          },
          {
            'type': 'match',
            'question': 'Traduce "Wara"',
            'options': ['Pantalón', 'Camisa', 'Sombrero'],
            'correct': 'Pantalón',
            'image': '👖'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Poncho"?',
            'options': ['Punchu', 'Unku', 'Lliqlla'],
            'correct': 'Punchu',
            'image': '🧥'
          },
        ];

      case 19: // Llank'ay (Trabajo)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Trabajar"?',
            'options': ['Llank\'ay', 'Pukllay', 'Samay'],
            'correct': 'Llank\'ay',
            'image': '💼'
          },
          {
            'type': 'match',
            'question': 'Traduce "Yachachiq"',
            'options': ['Profesor', 'Médico', 'Agricultor'],
            'correct': 'Profesor',
            'image': '👨‍🏫'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Médico"?',
            'options': ['Hampiq', 'Tarpuq', 'Rantiq'],
            'correct': 'Hampiq',
            'image': '👨‍⚕️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Yo trabajo"',
            'words': ['llank\'ani', 'Ñuqa'],
            'correct': 'Ñuqa llank\'ani',
            'image': '👷'
          },
          {
            'type': 'match',
            'question': 'Traduce "Tarpuq"',
            'options': ['Agricultor', 'Cocinero', 'Pescador'],
            'correct': 'Agricultor',
            'image': '👨‍🌾'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Vendedor"?',
            'options': ['Rantiq', 'Wayk\'uq', 'Challwaq'],
            'correct': 'Rantiq',
            'image': '🧑‍💼'
          },
          {
            'type': 'match',
            'question': 'Traduce "Wayk\'uq"',
            'options': ['Cocinero', 'Pescador', 'Artesano'],
            'correct': 'Cocinero',
            'image': '👨‍🍳'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Artesano"?',
            'options': ['Kamayuq', 'Yachaq', 'Llank\'aq'],
            'correct': 'Kamayuq',
            'image': '🧑‍🎨'
          },
        ];

      case 20: // Puriy (Viajes)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Viajar"?',
            'options': ['Puriy', 'Chayay', 'Kutiy'],
            'correct': 'Puriy',
            'image': '🧳'
          },
          {
            'type': 'match',
            'question': 'Traduce "Chayay"',
            'options': ['Llegar', 'Salir', 'Caminar'],
            'correct': 'Llegar',
            'image': '🏁'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Regresar"?',
            'options': ['Kutiy', 'Puriy', 'Riy'],
            'correct': 'Kutiy',
            'image': '🔙'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Yo viajo"',
            'words': ['purini', 'Ñuqa'],
            'correct': 'Ñuqa purini',
            'image': '✈️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Riy"',
            'options': ['Ir', 'Venir', 'Quedarse'],
            'correct': 'Ir',
            'image': '🚶'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Venir"?',
            'options': ['Hamuy', 'Riy', 'Suyay'],
            'correct': 'Hamuy',
            'image': '🙋'
          },
          {
            'type': 'match',
            'question': 'Traduce "Suyay"',
            'options': ['Esperar', 'Correr', 'Volar'],
            'correct': 'Esperar',
            'image': '⏳'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Buen viaje"',
            'words': ['puriyta', 'Allin'],
            'correct': 'Allin puriyta',
            'image': '👋'
          },
        ];

      // =========== UNIDAD 3 - AVANZADO ===========
      case 21: // Qhatu (Mercado)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Mercado"?',
            'options': ['Qhatu', 'Tienda', 'Wasi'],
            'correct': 'Qhatu',
            'image': '🛒'
          },
          {
            'type': 'match',
            'question': 'Traduce "Rantiy"',
            'options': ['Comprar', 'Vender', 'Pagar'],
            'correct': 'Comprar',
            'image': '💳'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Vender"?',
            'options': ['Qhatuy', 'Rantiy', 'Quy'],
            'correct': 'Qhatuy',
            'image': '🏪'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "¿Cuánto cuesta?"',
            'words': ['Hayk\'a', 'chaniki?'],
            'correct': 'Hayk\'a chaniki?',
            'image': '💰'
          },
          {
            'type': 'match',
            'question': 'Traduce "Qullqi"',
            'options': ['Dinero/Plata', 'Oro', 'Precio'],
            'correct': 'Dinero/Plata',
            'image': '💵'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Barato"?',
            'options': ['Pisipaq', 'Chaniyuq', 'Sumaq'],
            'correct': 'Pisipaq',
            'image': '🏷️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Chaniyuq"',
            'options': ['Caro', 'Barato', 'Gratis'],
            'correct': 'Caro',
            'image': '💎'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Quiero comprar papas"',
            'words': ['munani', 'Papata', 'rantiy'],
            'correct': 'Papata rantiy munani',
            'image': '🥔'
          },
        ];

      case 22: // Qhali kay (Salud)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Salud/Estar sano"?',
            'options': ['Qhali kay', 'Unquy', 'Hampiy'],
            'correct': 'Qhali kay',
            'image': '🏥'
          },
          {
            'type': 'match',
            'question': 'Traduce "Unquy"',
            'options': ['Enfermedad', 'Medicina', 'Doctor'],
            'correct': 'Enfermedad',
            'image': '🤒'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Medicina"?',
            'options': ['Hampi', 'Unquy', 'Qhali'],
            'correct': 'Hampi',
            'image': '💊'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Me duele la cabeza"',
            'words': ['nanawan', 'Umay'],
            'correct': 'Umay nanawan',
            'image': '🤕'
          },
          {
            'type': 'match',
            'question': 'Traduce "Hampikamayuq"',
            'options': ['Doctor/Curandero', 'Enfermero', 'Hospital'],
            'correct': 'Doctor/Curandero',
            'image': '👨‍⚕️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Curar"?',
            'options': ['Hampiy', 'Unquy', 'Wañuy'],
            'correct': 'Hampiy',
            'image': '💉'
          },
          {
            'type': 'match',
            'question': 'Traduce "Ñak\'ariy"',
            'options': ['Dolor/Sufrir', 'Alivio', 'Descanso'],
            'correct': 'Dolor/Sufrir',
            'image': '😣'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Estoy bien" (respuesta de salud)',
            'words': ['kashani', 'Qhali'],
            'correct': 'Qhali kashani',
            'image': '💪'
          },
        ];

      case 23: // Raymi (Fiestas)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Fiesta"?',
            'options': ['Raymi', 'Tusuy', 'Takiy'],
            'correct': 'Raymi',
            'image': '🎉'
          },
          {
            'type': 'match',
            'question': 'Traduce "Inti Raymi"',
            'options': ['Fiesta del Sol', 'Fiesta de la Luna', 'Año Nuevo'],
            'correct': 'Fiesta del Sol',
            'image': '☀️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Bailar"?',
            'options': ['Tusuy', 'Takiy', 'Puklllay'],
            'correct': 'Tusuy',
            'image': '💃'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "¡Feliz fiesta!"',
            'words': ['raymita!', 'Kusikuy'],
            'correct': 'Kusikuy raymita!',
            'image': '🎊'
          },
          {
            'type': 'match',
            'question': 'Traduce "Killa Raymi"',
            'options': [
              'Fiesta de la Luna',
              'Fiesta del Sol',
              'Fiesta del Agua'
            ],
            'correct': 'Fiesta de la Luna',
            'image': '🌙'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Celebrar"?',
            'options': ['Raymichay', 'Tusuy', 'Upyay'],
            'correct': 'Raymichay',
            'image': '🥳'
          },
          {
            'type': 'match',
            'question': 'Traduce "Chicha"',
            'options': [
              'Bebida de maíz fermentado',
              'Comida tradicional',
              'Postre'
            ],
            'correct': 'Bebida de maíz fermentado',
            'image': '🍺'
          },
          {
            'type': 'multiple',
            'question': '¿Qué es "Pachamama Raymi"?',
            'options': [
              'Fiesta de la Madre Tierra',
              'Fiesta del Agua',
              'Fiesta del Fuego'
            ],
            'correct': 'Fiesta de la Madre Tierra',
            'image': '🌍'
          },
        ];

      case 24: // Ñan (Direcciones)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Camino"?',
            'options': ['Ñan', 'Wasi', 'Llaqta'],
            'correct': 'Ñan',
            'image': '🛤️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Pañaman"',
            'options': ['A la derecha', 'A la izquierda', 'Adelante'],
            'correct': 'A la derecha',
            'image': '➡️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "A la izquierda"?',
            'options': ['Lluq\'iman', 'Pañaman', 'Qhipaman'],
            'correct': 'Lluq\'iman',
            'image': '⬅️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Sigue recto"',
            'words': ['riy', 'Chiqan'],
            'correct': 'Chiqan riy',
            'image': '⬆️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Qhipaman"',
            'options': ['Atrás', 'Adelante', 'Arriba'],
            'correct': 'Atrás',
            'image': '🔙'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Cerca"?',
            'options': ['Kaylla', 'Karu', 'Uray'],
            'correct': 'Kaylla',
            'image': '📍'
          },
          {
            'type': 'match',
            'question': 'Traduce "Karu"',
            'options': ['Lejos', 'Cerca', 'Aquí'],
            'correct': 'Lejos',
            'image': '🏔️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "¿Dónde está el mercado?"',
            'words': ['qhatuqa?', 'Maypitaq'],
            'correct': 'Maypitaq qhatuqa?',
            'image': '🧭'
          },
        ];

      case 25: // Tarpuy (Agricultura)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Sembrar"?',
            'options': ['Tarpuy', 'Pallay', 'Hallmay'],
            'correct': 'Tarpuy',
            'image': '🌱'
          },
          {
            'type': 'match',
            'question': 'Traduce "Pallay"',
            'options': ['Cosechar', 'Sembrar', 'Regar'],
            'correct': 'Cosechar',
            'image': '🌾'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Tierra/Suelo"?',
            'options': ['Allpa', 'Yaku', 'Wayra'],
            'correct': 'Allpa',
            'image': '🪴'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Trabajo en la chacra"',
            'words': ['llank\'ani', 'Chakrapi'],
            'correct': 'Chakrapi llank\'ani',
            'image': '👨‍🌾'
          },
          {
            'type': 'match',
            'question': 'Traduce "Chakra"',
            'options': ['Campo/Chacra', 'Casa', 'Río'],
            'correct': 'Campo/Chacra',
            'image': '🏞️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Regar"?',
            'options': ['Qarpay', 'Tarpuy', 'Tikay'],
            'correct': 'Qarpay',
            'image': '💧'
          },
          {
            'type': 'match',
            'question': 'Traduce "Hallmay"',
            'options': ['Aporcar', 'Sembrar', 'Cosechar'],
            'correct': 'Aporcar',
            'image': '⛏️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Semilla"?',
            'options': ['Muhu', 'Ruru', 'Sara'],
            'correct': 'Muhu',
            'image': '🫘'
          },
        ];

      case 26: // Takiy (Música)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Cantar"?',
            'options': ['Takiy', 'Tusuy', 'Waqay'],
            'correct': 'Takiy',
            'image': '🎤'
          },
          {
            'type': 'match',
            'question': 'Traduce "Quena"',
            'options': ['Flauta andina', 'Tambor', 'Guitarra'],
            'correct': 'Flauta andina',
            'image': '🪈'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Tocar (instrumento)"?',
            'options': ['Tocay/Waqachiy', 'Takiy', 'Tusuy'],
            'correct': 'Tocay/Waqachiy',
            'image': '🎶'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Me gusta cantar"',
            'words': ['gustawan', 'Takiy'],
            'correct': 'Takiy gustawan',
            'image': '🎵'
          },
          {
            'type': 'match',
            'question': 'Traduce "Tinya"',
            'options': ['Tambor pequeño', 'Flauta', 'Arpa'],
            'correct': 'Tambor pequeño',
            'image': '🥁'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Canción"?',
            'options': ['Taki', 'Tusuy', 'Rimanakuy'],
            'correct': 'Taki',
            'image': '📻'
          },
          {
            'type': 'match',
            'question': 'Traduce "Charango"',
            'options': ['Pequeña guitarra andina', 'Flauta grande', 'Tambor'],
            'correct': 'Pequeña guitarra andina',
            'image': '🎸'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Escuchar"?',
            'options': ['Uyariy', 'Qhaway', 'Rimay'],
            'correct': 'Uyariy',
            'image': '👂'
          },
        ];

      case 27: // Willakuy (Historias)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Historia/Cuento"?',
            'options': ['Willakuy', 'Rimay', 'Yachay'],
            'correct': 'Willakuy',
            'image': '📖'
          },
          {
            'type': 'match',
            'question': 'Traduce "Ñawpa pacha"',
            'options': ['Tiempo antiguo', 'Tiempo futuro', 'Ahora'],
            'correct': 'Tiempo antiguo',
            'image': '⏳'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Abuelo" (cuenta historias)?',
            'options': ['Hatun tayta', 'Tayta', 'Wawa'],
            'correct': 'Hatun tayta',
            'image': '👴'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Había una vez..."',
            'words': ['karan...', 'Huk', 'kuti'],
            'correct': 'Huk kuti karan...',
            'image': '📚'
          },
          {
            'type': 'match',
            'question': 'Traduce "Apukunamanta"',
            'options': [
              'Sobre los Apus/Montañas',
              'Sobre los ríos',
              'Sobre el sol'
            ],
            'correct': 'Sobre los Apus/Montañas',
            'image': '🏔️'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Leyenda"?',
            'options': ['Hawariykuna', 'Willakuy', 'Taki'],
            'correct': 'Hawariykuna',
            'image': '🐉'
          },
          {
            'type': 'match',
            'question': 'Traduce "Kuntur"',
            'options': ['Cóndor', 'Águila', 'Halcón'],
            'correct': 'Cóndor',
            'image': '🦅'
          },
          {
            'type': 'multiple',
            'question': '¿Qué significa "Ukuku"?',
            'options': ['Oso andino', 'Puma', 'Zorro'],
            'correct': 'Oso andino',
            'image': '🐻'
          },
        ];

      case 28: // Hanan Pacha (Cosmos)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Cielo/Mundo de arriba"?',
            'options': ['Hanan Pacha', 'Kay Pacha', 'Ukhu Pacha'],
            'correct': 'Hanan Pacha',
            'image': '🌌'
          },
          {
            'type': 'match',
            'question': 'Traduce "Quyllur"',
            'options': ['Estrella', 'Sol', 'Luna'],
            'correct': 'Estrella',
            'image': '⭐'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Sol"?',
            'options': ['Inti', 'Killa', 'Quyllur'],
            'correct': 'Inti',
            'image': '☀️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "La luna es hermosa"',
            'words': ['sumaqmi', 'Killaqa'],
            'correct': 'Killaqa sumaqmi',
            'image': '🌕'
          },
          {
            'type': 'match',
            'question': 'Traduce "Kay Pacha"',
            'options': [
              'Este mundo/Tierra',
              'Mundo de arriba',
              'Mundo de abajo'
            ],
            'correct': 'Este mundo/Tierra',
            'image': '🌍'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Arcoíris"?',
            'options': ['K\'uychi', 'Para', 'Illapa'],
            'correct': 'K\'uychi',
            'image': '🌈'
          },
          {
            'type': 'match',
            'question': 'Traduce "Illapa"',
            'options': ['Rayo/Relámpago', 'Trueno', 'Lluvia'],
            'correct': 'Rayo/Relámpago',
            'image': '⚡'
          },
          {
            'type': 'multiple',
            'question': '¿Qué es "Ukhu Pacha"?',
            'options': [
              'Mundo de abajo/Interior',
              'Mundo de arriba',
              'Este mundo'
            ],
            'correct': 'Mundo de abajo/Interior',
            'image': '🌋'
          },
        ];

      // =========== UNIDAD 4 - CONVERSACIONAL ===========
      case 29: // Antawa (En el Bus)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Bus/Carro"?',
            'options': ['Antawa', 'Wasi', 'Ñan'],
            'correct': 'Antawa',
            'image': '🚌'
          },
          {
            'type': 'match',
            'question': 'Traduce "Mayman rin?"',
            'options': ['¿A dónde va?', '¿De dónde viene?', '¿Cuánto cuesta?'],
            'correct': '¿A dónde va?',
            'image': '🗺️'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Quiero bajar aquí"',
            'words': ['munani', 'uray', 'Kaypi'],
            'correct': 'Kaypi uray munani',
            'image': '🚏'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Parar/Detenerse"?',
            'options': ['Sayay', 'Puriy', 'Riy'],
            'correct': 'Sayay',
            'image': '🛑'
          },
          {
            'type': 'match',
            'question': 'Traduce "Hayk\'a chanin?"',
            'options': ['¿Cuánto cuesta?', '¿A dónde va?', '¿Cuánto falta?'],
            'correct': '¿Cuánto cuesta?',
            'image': '💰'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Pasajero"?',
            'options': ['Puriq', 'Antawaq', 'Llamk\'aq'],
            'correct': 'Puriq',
            'image': '🧑‍🤝‍🧑'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Voy a Cusco"',
            'words': ['rishani', 'Qusquman'],
            'correct': 'Qusquman rishani',
            'image': '🏙️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Sayariy!"',
            'options': ['¡Para!/¡Detente!', '¡Sube!', '¡Baja!'],
            'correct': '¡Para!/¡Detente!',
            'image': '✋'
          },
        ];

      case 30: // Mikhuy wasi (Restaurante)
        questions = [
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Restaurante"?',
            'options': ['Mikhuy wasi', 'Hatun wasi', 'Qhatu'],
            'correct': 'Mikhuy wasi',
            'image': '🍽️'
          },
          {
            'type': 'match',
            'question': 'Traduce "Yarqasqa kashani"',
            'options': ['Tengo hambre', 'Tengo sed', 'Estoy lleno'],
            'correct': 'Tengo hambre',
            'image': '😋'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Quiero agua, por favor"',
            'words': ['munani,', 'Yakuta', 'ama hina kaspa'],
            'correct': 'Yakuta munani, ama hina kaspa',
            'image': '💧'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "Delicioso"?',
            'options': ['Mishki', 'Qhapaq', 'Sinchi'],
            'correct': 'Mishki',
            'image': '😍'
          },
          {
            'type': 'match',
            'question': 'Traduce "Ch\'akisqa kashani"',
            'options': ['Tengo sed', 'Tengo hambre', 'Estoy cansado'],
            'correct': 'Tengo sed',
            'image': '🥤'
          },
          {
            'type': 'multiple',
            'question': '¿Cómo se dice "La cuenta"?',
            'options': ['Yupana', 'Qullqi', 'Rantin'],
            'correct': 'Yupana',
            'image': '🧾'
          },
          {
            'type': 'sentence',
            'question': 'Ordena: "Muy rico, gracias"',
            'words': ['mishki,', 'Anchata', 'añay'],
            'correct': 'Anchata mishki, añay',
            'image': '👍'
          },
          {
            'type': 'match',
            'question': 'Traduce "Saksasqa kashani"',
            'options': ['Estoy lleno/satisfecho', 'Tengo hambre', 'Quiero más'],
            'correct': 'Estoy lleno/satisfecho',
            'image': '😌'
          },
        ];

      case 99: // Errores Comunes (Práctica)
        questions = [
          {
            'type': 'multiple',
            'question': 'Para hacer una pregunta, ¿qué sufijo usas?',
            'options': ['-chu', '-pis', '-qa'],
            'correct': '-chu',
            'image': '❓'
          },
          {
            'type': 'sentence',
            'question':
                'Orden correcto: "Yo como pan" (Recuerda: el verbo va al final)',
            'words': ['mikuni', 'Ñuqa', 't\'antata'],
            'correct': 'Ñuqa t\'antata mikuni',
            'image': '🥖'
          },
          {
            'type': 'match',
            'question': 'No confundas "Ari" (Sí) con "Mana" (No)',
            'options': ['Sí', 'No', 'Tal vez'],
            'correct': 'Sí',
            'image': '✅'
          },
          {
            'type': 'multiple',
            'question': '¿Cuál es la forma correcta de decir "Tu casa"?',
            'options': ['Wasiyki', 'Wasiy', 'Wasi'],
            'correct': 'Wasiyki',
            'image': '🏠'
          },
          {
            'type': 'multiple',
            'question':
                '"-y" al final indica posesión. ¿Qué significa "Mamay"?',
            'options': ['Mi madre', 'Tu madre', 'La madre'],
            'correct': 'Mi madre',
            'image': '👩'
          },
          {
            'type': 'match',
            'question': 'En Quechua el adjetivo va ANTES del sustantivo',
            'options': [
              'Puka t\'ika (Flor roja)',
              'T\'ika puka',
              'Ambas son correctas'
            ],
            'correct': 'Puka t\'ika (Flor roja)',
            'image': '🌹'
          },
        ];

      default:
        // Para modo repaso (99) o contrarreloj (100) o cualquier otro
        // Devolver preguntas aleatorias de todas las lecciones
        if (lessonNumber >= 99) {
          final List<Map<String, dynamic>> allQuestions = [];
          for (int i = 1; i <= 30; i++) {
            allQuestions.addAll(getQuestions(i));
          }
          allQuestions.shuffle();
          return allQuestions.take(15).toList();
        }
        questions = [
          {
            'type': 'multiple',
            'question': 'Error',
            'options': ['Ok'],
            'correct': 'Ok',
            'image': '❌'
          }
        ];
    }
    return _shuffleOptions(questions);
  }
}
