/// Modelo que representa un logro en la app
class Achievement {
  final String id;
  final String title;
  final String description;
  final String emoji;
  final AchievementType type;
  final int targetValue;
  final int rewardXp;
  final bool isUnlocked;
  final DateTime? unlockedAt;

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.emoji,
    required this.type,
    required this.targetValue,
    this.rewardXp = 50,
    this.isUnlocked = false,
    this.unlockedAt,
  });

  Achievement copyWith({
    bool? isUnlocked,
    DateTime? unlockedAt,
  }) {
    return Achievement(
      id: id,
      title: title,
      description: description,
      emoji: emoji,
      type: type,
      targetValue: targetValue,
      rewardXp: rewardXp,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      unlockedAt: unlockedAt ?? this.unlockedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'isUnlocked': isUnlocked,
      'unlockedAt': unlockedAt,
    };
  }

  factory Achievement.fromMap(Map<String, dynamic> map, Achievement template) {
    return template.copyWith(
      isUnlocked: map['isUnlocked'] ?? false,
      unlockedAt: map['unlockedAt']?.toDate(),
    );
  }
}

enum AchievementType {
  lessons,      // Completar X lecciones
  streak,       // Racha de X días
  xp,           // Acumular X XP
  perfectScore, // Lecciones perfectas
  practice,     // Sesiones de práctica
  firstLesson,  // Primera lección
  firstWeek,    // Primera semana
}

/// Lista de todos los logros disponibles
class AchievementsList {
  static const List<Achievement> all = [
    // Logros de inicio
    Achievement(
      id: 'first_lesson',
      title: 'Primeros Pasos',
      description: 'Completa tu primera lección',
      emoji: '🎯',
      type: AchievementType.firstLesson,
      targetValue: 1,
      rewardXp: 25,
    ),
    Achievement(
      id: 'lessons_5',
      title: 'Estudiante',
      description: 'Completa 5 lecciones',
      emoji: '📚',
      type: AchievementType.lessons,
      targetValue: 5,
      rewardXp: 50,
    ),
    Achievement(
      id: 'lessons_10',
      title: 'Dedicado',
      description: 'Completa 10 lecciones',
      emoji: '🌟',
      type: AchievementType.lessons,
      targetValue: 10,
      rewardXp: 100,
    ),
    Achievement(
      id: 'lessons_20',
      title: 'Maestro',
      description: 'Completa 20 lecciones',
      emoji: '🏆',
      type: AchievementType.lessons,
      targetValue: 20,
      rewardXp: 200,
    ),
    
    // Logros de racha
    Achievement(
      id: 'streak_3',
      title: 'Constante',
      description: 'Mantén una racha de 3 días',
      emoji: '🔥',
      type: AchievementType.streak,
      targetValue: 3,
      rewardXp: 30,
    ),
    Achievement(
      id: 'streak_7',
      title: 'En Llamas',
      description: 'Mantén una racha de 7 días',
      emoji: '💪',
      type: AchievementType.streak,
      targetValue: 7,
      rewardXp: 75,
    ),
    Achievement(
      id: 'streak_14',
      title: 'Imparable',
      description: 'Mantén una racha de 14 días',
      emoji: '⚡',
      type: AchievementType.streak,
      targetValue: 14,
      rewardXp: 150,
    ),
    Achievement(
      id: 'streak_30',
      title: 'Leyenda',
      description: 'Mantén una racha de 30 días',
      emoji: '👑',
      type: AchievementType.streak,
      targetValue: 30,
      rewardXp: 300,
    ),
    
    // Logros de XP
    Achievement(
      id: 'xp_100',
      title: 'Principiante',
      description: 'Acumula 100 XP',
      emoji: '✨',
      type: AchievementType.xp,
      targetValue: 100,
      rewardXp: 25,
    ),
    Achievement(
      id: 'xp_500',
      title: 'Aprendiz',
      description: 'Acumula 500 XP',
      emoji: '💫',
      type: AchievementType.xp,
      targetValue: 500,
      rewardXp: 50,
    ),
    Achievement(
      id: 'xp_1000',
      title: 'Sabio',
      description: 'Acumula 1000 XP',
      emoji: '🧠',
      type: AchievementType.xp,
      targetValue: 1000,
      rewardXp: 100,
    ),
    Achievement(
      id: 'xp_5000',
      title: 'Experto',
      description: 'Acumula 5000 XP',
      emoji: '🎓',
      type: AchievementType.xp,
      targetValue: 5000,
      rewardXp: 250,
    ),
    
    // Logros especiales
    Achievement(
      id: 'perfect_3',
      title: 'Perfeccionista',
      description: 'Completa 3 lecciones sin errores',
      emoji: '💯',
      type: AchievementType.perfectScore,
      targetValue: 3,
      rewardXp: 75,
    ),
    Achievement(
      id: 'practice_5',
      title: 'Practicante',
      description: 'Completa 5 sesiones de práctica',
      emoji: '🏋️',
      type: AchievementType.practice,
      targetValue: 5,
      rewardXp: 50,
    ),
  ];

  static Achievement? getById(String id) {
    try {
      return all.firstWhere((a) => a.id == id);
    } catch (_) {
      return null;
    }
  }
}
