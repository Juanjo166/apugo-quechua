/// dialogue_data.dart
/// Datos de diálogos interactivos para ApuGO
/// Cada diálogo simula una conversación real en Quechua
library;

class DialogueData {
  /// Lista de todos los diálogos disponibles
  static final List<Map<String, dynamic>> dialogues = [
    {
      'id': 1,
      'title': 'Saludos en la Calle',
      'subtitle': 'Napaykuy karu llaqtapi',
      'icon': '👋',
      'difficulty': 'básico',
      'xpReward': 20,
      'description': 'Aprende a saludar a alguien en la calle',
    },
    {
      'id': 2,
      'title': 'En el Mercado',
      'subtitle': 'Qhatupi',
      'icon': '🛒',
      'difficulty': 'básico',
      'xpReward': 25,
      'description': 'Compra frutas en el mercado',
    },
    {
      'id': 3,
      'title': 'Pidiendo Direcciones',
      'subtitle': 'Ñanta tapukuy',
      'icon': '🧭',
      'difficulty': 'intermedio',
      'xpReward': 30,
      'description': 'Pregunta cómo llegar a un lugar',
    },
    {
      'id': 4,
      'title': 'En el Restaurante',
      'subtitle': 'Mikhuy wasipi',
      'icon': '🍽️',
      'difficulty': 'intermedio',
      'xpReward': 30,
      'description': 'Ordena comida en un restaurante',
    },
    {
      'id': 5,
      'title': 'Conociendo a Alguien',
      'subtitle': 'Riqsinakuy',
      'icon': '🤝',
      'difficulty': 'básico',
      'xpReward': 20,
      'description': 'Preséntate y conoce a una nueva persona',
    },
    {
      'id': 6,
      'title': 'En el Bus',
      'subtitle': 'Antawapi',
      'icon': '🚌',
      'difficulty': 'intermedio',
      'xpReward': 25,
      'description': 'Viaja en transporte público',
    },
    {
      'id': 7,
      'title': 'Visita al Doctor',
      'subtitle': 'Hampikamayuqman riy',
      'icon': '🏥',
      'difficulty': 'avanzado',
      'xpReward': 35,
      'description': 'Describe tus síntomas al doctor',
    },
    {
      'id': 8,
      'title': 'En una Fiesta',
      'subtitle': 'Raymipi',
      'icon': '🎉',
      'difficulty': 'avanzado',
      'xpReward': 35,
      'description': 'Conversa en una celebración tradicional',
    },
  ];

  /// Obtiene los pasos de un diálogo específico
  static List<Map<String, dynamic>> getDialogueSteps(int dialogueId) {
    switch (dialogueId) {
      case 1: // Saludos en la Calle
        return [
          {
            'type': 'narration',
            'text':
                'Estás caminando por la calle y te encuentras con María, una vecina.',
            'image': '🚶‍♂️',
          },
          {
            'type': 'npc_speaks',
            'speaker': 'María',
            'avatar': '👩',
            'quechua': '¡Allinllachu!',
            'spanish': '¡Hola! (¿Estás bien?)',
          },
          {
            'type': 'user_choice',
            'prompt': '¿Cómo respondes?',
            'options': [
              {
                'quechua': 'Allinllanmi, qamrí?',
                'spanish': 'Bien, ¿y tú?',
                'correct': true
              },
              {'quechua': 'Mana', 'spanish': 'No', 'correct': false},
              {
                'quechua': 'Imaynallan',
                'spanish': '¿Cómo estás?',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'María',
            'avatar': '👩',
            'quechua': 'Allinllanmi, añay. ¿Mayman richkanki?',
            'spanish': 'Estoy bien, gracias. ¿A dónde vas?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Responde que vas al mercado:',
            'options': [
              {
                'quechua': 'Qhatuman rishani',
                'spanish': 'Voy al mercado',
                'correct': true
              },
              {
                'quechua': 'Wasiman rishani',
                'spanish': 'Voy a casa',
                'correct': false
              },
              {
                'quechua': 'Mana yachanichu',
                'spanish': 'No sé',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'María',
            'avatar': '👩',
            'quechua': '¡Allin! Tupananchikkama.',
            'spanish': '¡Bien! Hasta que nos encontremos.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Despídete:',
            'options': [
              {
                'quechua': 'Tupananchikkama',
                'spanish': 'Hasta pronto',
                'correct': true
              },
              {'quechua': 'Ari', 'spanish': 'Sí', 'correct': false},
              {
                'quechua': 'Allinllanmi',
                'spanish': 'Estoy bien',
                'correct': false
              },
            ],
          },
          {
            'type': 'narration',
            'text':
                '¡Excelente! Has completado tu primera conversación en Quechua.',
            'image': '🎉',
          },
        ];

      case 2: // En el Mercado
        return [
          {
            'type': 'narration',
            'text': 'Llegas al mercado. Una vendedora te llama.',
            'image': '🏪',
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Vendedora',
            'avatar': '👩‍🌾',
            'quechua': '¡Papachata apamuy! ¡Sumaq papakuna!',
            'spanish': '¡Ven a llevar papitas! ¡Papas bonitas!',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pregunta el precio:',
            'options': [
              {
                'quechua': 'Hayk\'ataq chaninqa?',
                'spanish': '¿Cuánto cuesta?',
                'correct': true
              },
              {
                'quechua': 'Imataq kayqa?',
                'spanish': '¿Qué es esto?',
                'correct': false
              },
              {
                'quechua': 'Mana munanichu',
                'spanish': 'No quiero',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Vendedora',
            'avatar': '👩‍🌾',
            'quechua': 'Kimsa sol kilo. Sumaq papan.',
            'spanish': 'Tres soles el kilo. Son buenas papas.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pide dos kilos:',
            'options': [
              {
                'quechua': 'Iskay kilota qoway',
                'spanish': 'Dame dos kilos',
                'correct': true
              },
              {
                'quechua': 'Huk kilota qoway',
                'spanish': 'Dame un kilo',
                'correct': false
              },
              {'quechua': 'Chaniyuqmi', 'spanish': 'Es caro', 'correct': false},
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Vendedora',
            'avatar': '👩‍🌾',
            'quechua': 'Kayqa. Suqta sol, ama hina kaspa.',
            'spanish': 'Aquí tienes. Seis soles, por favor.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Agradece y despídete:',
            'options': [
              {
                'quechua': 'Añay, tupananchikkama',
                'spanish': 'Gracias, hasta pronto',
                'correct': true
              },
              {'quechua': 'Mana', 'spanish': 'No', 'correct': false},
              {
                'quechua': 'Allinllanmi',
                'spanish': 'Estoy bien',
                'correct': false
              },
            ],
          },
          {
            'type': 'narration',
            'text': '¡Muy bien! Compraste papas en el mercado.',
            'image': '🥔',
          },
        ];

      case 3: // Pidiendo Direcciones
        return [
          {
            'type': 'narration',
            'text': 'Estás perdido y necesitas encontrar la plaza principal.',
            'image': '🗺️',
          },
          {
            'type': 'user_choice',
            'prompt': 'Llama la atención de alguien:',
            'options': [
              {
                'quechua': 'Ama hina kaspa, yanapaway',
                'spanish': 'Por favor, ayúdame',
                'correct': true
              },
              {'quechua': 'Hamuy', 'spanish': 'Ven', 'correct': false},
              {'quechua': 'Rimay', 'spanish': 'Habla', 'correct': false},
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Señor',
            'avatar': '👨',
            'quechua': 'Arí, imapitataq yanapasqayki?',
            'spanish': 'Sí, ¿en qué te puedo ayudar?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pregunta dónde está la plaza:',
            'options': [
              {
                'quechua': 'Maypitaq hatun plazaqa?',
                'spanish': '¿Dónde está la plaza grande?',
                'correct': true
              },
              {
                'quechua': 'Imataq sutiki?',
                'spanish': '¿Cuál es tu nombre?',
                'correct': false
              },
              {
                'quechua': 'Hayk\'a chanin?',
                'spanish': '¿Cuánto cuesta?',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Señor',
            'avatar': '👨',
            'quechua': 'Chiqanta riy, chaymanta lluq\'iman kutiriy.',
            'spanish': 'Ve derecho, luego voltea a la izquierda.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pregunta si está lejos:',
            'options': [
              {
                'quechua': 'Karuchu?',
                'spanish': '¿Está lejos?',
                'correct': true
              },
              {
                'quechua': 'Imaynallan?',
                'spanish': '¿Cómo estás?',
                'correct': false
              },
              {
                'quechua': 'Pitaq qam?',
                'spanish': '¿Quién eres tú?',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Señor',
            'avatar': '👨',
            'quechua': 'Manan, kayllapi. Pichqa minutolla.',
            'spanish': 'No, está cerca. Solo cinco minutos.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Agradece:',
            'options': [
              {
                'quechua': 'Anchatapuni añay!',
                'spanish': '¡Muchas gracias!',
                'correct': true
              },
              {'quechua': 'Ari', 'spanish': 'Sí', 'correct': false},
              {'quechua': 'Mana', 'spanish': 'No', 'correct': false},
            ],
          },
          {
            'type': 'narration',
            'text': '¡Perfecto! Ahora sabes cómo llegar a la plaza.',
            'image': '🎯',
          },
        ];

      case 4: // En el Restaurante
        return [
          {
            'type': 'narration',
            'text': 'Entras a un restaurante típico. El mozo se acerca.',
            'image': '🍽️',
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Mozo',
            'avatar': '👨‍🍳',
            'quechua': 'Allinllachu! Imatata munanki mikhuyta?',
            'spanish': '¡Hola! ¿Qué deseas comer?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pregunta qué tienen:',
            'options': [
              {
                'quechua': 'Imataq tiyan mikhunapaq?',
                'spanish': '¿Qué hay para comer?',
                'correct': true
              },
              {
                'quechua': 'Hayk\'ataq?',
                'spanish': '¿Cuánto es?',
                'correct': false
              },
              {
                'quechua': 'Mana munanichu',
                'spanish': 'No quiero',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Mozo',
            'avatar': '👨‍🍳',
            'quechua': 'Tiyanmi chupi, aycha kankaqa, chuñu lawataq.',
            'spanish': 'Hay sopa, carne asada y mazamorra de chuño.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pide sopa y carne:',
            'options': [
              {
                'quechua': 'Chupi aycha kankawan, ama hina kaspa',
                'spanish': 'Sopa con carne asada, por favor',
                'correct': true
              },
              {
                'quechua': 'Yakuta qoway',
                'spanish': 'Dame agua',
                'correct': false
              },
              {
                'quechua': 'Mana yacharinichu',
                'spanish': 'No sé',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Mozo',
            'avatar': '👨‍🍳',
            'quechua': 'Allinmi! Imatataq upyanki?',
            'spanish': '¡Bien! ¿Qué vas a tomar?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pide chicha:',
            'options': [
              {
                'quechua': 'Chichata, ama hina kaspa',
                'spanish': 'Chicha, por favor',
                'correct': true
              },
              {'quechua': 'Mikhunata', 'spanish': 'Comida', 'correct': false},
              {'quechua': 'Mana imata', 'spanish': 'Nada', 'correct': false},
            ],
          },
          {
            'type': 'narration',
            'text': 'El mozo trae tu comida. Se ve deliciosa.',
            'image': '🍲',
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Mozo',
            'avatar': '👨‍🍳',
            'quechua': 'Kayqa mikhunyki. Allin mikhuy!',
            'spanish': 'Aquí está tu comida. ¡Buen provecho!',
          },
          {
            'type': 'user_choice',
            'prompt': 'Di que está delicioso:',
            'options': [
              {
                'quechua': 'Mishkitapuni! Anchata gustawan',
                'spanish': '¡Muy rico! Me gusta mucho',
                'correct': true
              },
              {
                'quechua': 'Allinllanmi',
                'spanish': 'Estoy bien',
                'correct': false
              },
              {
                'quechua': 'Mana allinchu',
                'spanish': 'No está bien',
                'correct': false
              },
            ],
          },
          {
            'type': 'narration',
            'text': '¡Excelente! Disfrutaste una comida tradicional.',
            'image': '😋',
          },
        ];

      case 5: // Conociendo a Alguien
        return [
          {
            'type': 'narration',
            'text': 'En una reunión conoces a Pedro, un nuevo compañero.',
            'image': '🤝',
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Pedro',
            'avatar': '👨',
            'quechua': 'Allinllachu! Imataq sutiyki?',
            'spanish': '¡Hola! ¿Cuál es tu nombre?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Di tu nombre (elige una respuesta):',
            'options': [
              {
                'quechua': 'Sutiyqa [Tu nombre]. Qamrí?',
                'spanish': 'Mi nombre es [Tu nombre]. ¿Y tú?',
                'correct': true
              },
              {
                'quechua': 'Mana yachanichu',
                'spanish': 'No sé',
                'correct': false
              },
              {
                'quechua': 'Imaynallan?',
                'spanish': '¿Cómo estás?',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Pedro',
            'avatar': '👨',
            'quechua': 'Sutiyqa Pedro. Kusikunim riqsinayta.',
            'spanish': 'Mi nombre es Pedro. Me alegra conocerte.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Responde que también te alegra:',
            'options': [
              {
                'quechua': 'Ñuqapas kusikunim',
                'spanish': 'Yo también me alegro',
                'correct': true
              },
              {'quechua': 'Añay', 'spanish': 'Gracias', 'correct': false},
              {'quechua': 'Ari', 'spanish': 'Sí', 'correct': false},
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Pedro',
            'avatar': '👨',
            'quechua': 'Maymanta kanki?',
            'spanish': '¿De dónde eres?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Di de dónde eres:',
            'options': [
              {
                'quechua': 'Limamanta kani',
                'spanish': 'Soy de Lima',
                'correct': true
              },
              {
                'quechua': 'Qusquman rishani',
                'spanish': 'Voy a Cusco',
                'correct': false
              },
              {
                'quechua': 'Wasiypi kashani',
                'spanish': 'Estoy en mi casa',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Pedro',
            'avatar': '👨',
            'quechua': '¡Allin! Ñuqaqa Qusqumanta kani. Huq kutikama!',
            'spanish': '¡Bien! Yo soy de Cusco. ¡Hasta otra vez!',
          },
          {
            'type': 'user_choice',
            'prompt': 'Despídete:',
            'options': [
              {
                'quechua': 'Huq kutikama, Pedro!',
                'spanish': '¡Hasta otra vez, Pedro!',
                'correct': true
              },
              {'quechua': 'Mana', 'spanish': 'No', 'correct': false},
              {
                'quechua': 'Imaynallan?',
                'spanish': '¿Cómo estás?',
                'correct': false
              },
            ],
          },
          {
            'type': 'narration',
            'text': '¡Muy bien! Hiciste un nuevo amigo.',
            'image': '🎊',
          },
        ];

      case 6: // En el Bus
        return [
          {
            'type': 'narration',
            'text': 'Necesitas tomar un bus a Pisaq. Te acercas al chofer.',
            'image': '🚌',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pregunta si va a Pisaq:',
            'options': [
              {
                'quechua': 'Pisaqmanchu rinki?',
                'spanish': '¿Vas a Pisaq?',
                'correct': true
              },
              {
                'quechua': 'Hayk\'ataq?',
                'spanish': '¿Cuánto es?',
                'correct': false
              },
              {
                'quechua': 'Imaynallan?',
                'spanish': '¿Cómo estás?',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Chofer',
            'avatar': '🧔',
            'quechua': 'Arí, Pisaqman rishani. Sekay!',
            'spanish': 'Sí, voy a Pisaq. ¡Sube!',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pregunta cuánto cuesta:',
            'options': [
              {
                'quechua': 'Hayk\'ataq chaninqa?',
                'spanish': '¿Cuánto cuesta?',
                'correct': true
              },
              {
                'quechua': 'Maypitaq?',
                'spanish': '¿Dónde está?',
                'correct': false
              },
              {
                'quechua': 'Pitaq qamqa?',
                'spanish': '¿Quién eres?',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Chofer',
            'avatar': '🧔',
            'quechua': 'Kimsa sol. Tiyakuy.',
            'spanish': 'Tres soles. Siéntate.',
          },
          {
            'type': 'narration',
            'text': 'Después de un rato, quieres bajar.',
            'image': '🛤️',
          },
          {
            'type': 'user_choice',
            'prompt': 'Di que quieres bajar:',
            'options': [
              {
                'quechua': 'Kaypi uraykuyta munani!',
                'spanish': '¡Quiero bajar aquí!',
                'correct': true
              },
              {
                'quechua': 'Puriyta munani',
                'spanish': 'Quiero caminar',
                'correct': false
              },
              {
                'quechua': 'Mikhuy munani',
                'spanish': 'Quiero comer',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Chofer',
            'avatar': '🧔',
            'quechua': 'Ya, sayarikusha. Allin puriyta!',
            'spanish': 'Ya, voy a parar. ¡Buen viaje!',
          },
          {
            'type': 'user_choice',
            'prompt': 'Agradece y despídete:',
            'options': [
              {
                'quechua': 'Añayki! Tupananchikkama!',
                'spanish': '¡Gracias! ¡Hasta pronto!',
                'correct': true
              },
              {'quechua': 'Mana', 'spanish': 'No', 'correct': false},
              {
                'quechua': 'Allinllanmi',
                'spanish': 'Estoy bien',
                'correct': false
              },
            ],
          },
          {
            'type': 'narration',
            'text': '¡Llegaste a tu destino!',
            'image': '🎯',
          },
        ];

      case 7: // Visita al Doctor
        return [
          {
            'type': 'narration',
            'text': 'Te sientes mal y vas al doctor.',
            'image': '🏥',
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Doctor',
            'avatar': '👨‍⚕️',
            'quechua': 'Allinllachu! Imapitaq yanapasqayki?',
            'spanish': '¡Hola! ¿En qué puedo ayudarte?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Explica que te sientes mal:',
            'options': [
              {
                'quechua': 'Mana allinchu kashani. Unquq kashani',
                'spanish': 'No estoy bien. Estoy enfermo',
                'correct': true
              },
              {
                'quechua': 'Allinllanmi',
                'spanish': 'Estoy bien',
                'correct': false
              },
              {
                'quechua': 'Yarqasqa kashani',
                'spanish': 'Tengo hambre',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Doctor',
            'avatar': '👨‍⚕️',
            'quechua': 'Imaynataq rikunki? Maytaq nanasunki?',
            'spanish': '¿Cómo te sientes? ¿Qué te duele?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Di que te duele la cabeza:',
            'options': [
              {
                'quechua': 'Umay nanawan. Rupaywantaq kashani',
                'spanish': 'Me duele la cabeza. Tengo fiebre',
                'correct': true
              },
              {
                'quechua': 'Chakiy nanawan',
                'spanish': 'Me duele el pie',
                'correct': false
              },
              {
                'quechua': 'Mana nanawanchu',
                'spanish': 'No me duele nada',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Doctor',
            'avatar': '👨‍⚕️',
            'quechua': 'Qhawariyki. Chiriwan kapunki. Kay hampita tumay.',
            'spanish': 'Déjame verte. Tienes gripe. Toma esta medicina.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Pregunta cómo tomar la medicina:',
            'options': [
              {
                'quechua': 'Imaynatataq tumana kay hampita?',
                'spanish': '¿Cómo debo tomar esta medicina?',
                'correct': true
              },
              {
                'quechua': 'Hayk\'ataq?',
                'spanish': '¿Cuánto cuesta?',
                'correct': false
              },
              {
                'quechua': 'Mana munanichu',
                'spanish': 'No quiero',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Doctor',
            'avatar': '👨‍⚕️',
            'quechua':
                'Kimsa kutita p\'unchawpi. Samakuy allin. Usqhaylla allin kanki.',
            'spanish': 'Tres veces al día. Descansa bien. Pronto estarás bien.',
          },
          {
            'type': 'user_choice',
            'prompt': 'Agradece al doctor:',
            'options': [
              {
                'quechua': 'Anchatapuni añayki, doctor!',
                'spanish': '¡Muchas gracias, doctor!',
                'correct': true
              },
              {'quechua': 'Ari', 'spanish': 'Sí', 'correct': false},
              {'quechua': 'Mana', 'spanish': 'No', 'correct': false},
            ],
          },
          {
            'type': 'narration',
            'text': '¡Muy bien! Aprendiste a describir síntomas en Quechua.',
            'image': '💊',
          },
        ];

      case 8: // En una Fiesta
        return [
          {
            'type': 'narration',
            'text': 'Estás en el Inti Raymi, la Fiesta del Sol.',
            'image': '☀️',
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Anciana',
            'avatar': '👵',
            'quechua': 'Allinllachu, wawqiy! Kusisqachu kanki Inti Raymipi?',
            'spanish': '¡Hola, hermano! ¿Estás feliz en el Inti Raymi?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Di que estás muy feliz:',
            'options': [
              {
                'quechua': 'Arí, anchata kusisqa kashani!',
                'spanish': '¡Sí, estoy muy feliz!',
                'correct': true
              },
              {
                'quechua': 'Mana kusisqachu',
                'spanish': 'No estoy feliz',
                'correct': false
              },
              {
                'quechua': 'Mana yachanichu',
                'spanish': 'No sé',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Anciana',
            'avatar': '👵',
            'quechua': 'Kunanqa Intita yupaychanchik. Tusunki?',
            'spanish': 'Ahora honramos al Sol. ¿Bailas?',
          },
          {
            'type': 'user_choice',
            'prompt': 'Di que sí quieres bailar:',
            'options': [
              {
                'quechua': 'Arí, tusuy munani!',
                'spanish': '¡Sí, quiero bailar!',
                'correct': true
              },
              {
                'quechua': 'Mana tusunichu',
                'spanish': 'No bailo',
                'correct': false
              },
              {
                'quechua': 'Sayk\'usqa kashani',
                'spanish': 'Estoy cansado',
                'correct': false
              },
            ],
          },
          {
            'type': 'narration',
            'text': 'Empiezan a tocar música tradicional con quenas y bombos.',
            'image': '🎵',
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Anciana',
            'avatar': '👵',
            'quechua': 'Takiy ñuqawan! "Intillay, intillay..."',
            'spanish': '¡Canta conmigo! "Sol mío, sol mío..."',
          },
          {
            'type': 'user_choice',
            'prompt': 'Únete al canto:',
            'options': [
              {
                'quechua': 'Intillay, intillay, k\'ancharimuway!',
                'spanish': '¡Sol mío, sol mío, ilumíname!',
                'correct': true
              },
              {
                'quechua': 'Mana takiymanchu',
                'spanish': 'No puedo cantar',
                'correct': false
              },
              {
                'quechua': 'Mana uyarinichu',
                'spanish': 'No escucho',
                'correct': false
              },
            ],
          },
          {
            'type': 'npc_speaks',
            'speaker': 'Anciana',
            'avatar': '👵',
            'quechua': '¡Sumaq! Quechua simiykita allinmi rimachkanki!',
            'spanish': '¡Hermoso! ¡Estás hablando bien el Quechua!',
          },
          {
            'type': 'user_choice',
            'prompt': 'Agradece el cumplido:',
            'options': [
              {
                'quechua': 'Añay mama! Yachachkani',
                'spanish': '¡Gracias señora! Estoy aprendiendo',
                'correct': true
              },
              {'quechua': 'Arí', 'spanish': 'Sí', 'correct': false},
              {'quechua': 'Mana', 'spanish': 'No', 'correct': false},
            ],
          },
          {
            'type': 'narration',
            'text':
                '¡Felicidades! Participaste en una celebración tradicional.',
            'image': '🎉',
          },
        ];

      default:
        return [
          {
            'type': 'narration',
            'text': 'Diálogo no encontrado.',
            'image': '❌',
          },
        ];
    }
  }
}
