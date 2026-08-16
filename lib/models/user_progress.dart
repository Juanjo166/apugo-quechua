import '../data/lesson_data.dart';

/// Modelo que representa el progreso del usuario en la app
class UserProgress {
  final String uid;
  final String email;
  final int totalXp;
  final int streak;
  final int hearts;
  final int crowns;
  final String league;
  final DateTime joinedAt;
  final DateTime lastActivityAt;
  final Map<int, LessonProgress> lessonsProgress;
  final Map<String, DateTime> unlockedAchievements; // ID -> fecha de desbloqueo
  final int perfectLessons; // Lecciones distintas completadas sin errores
  final int practiceCompleted; // Sesiones de práctica completadas
  final Map<String, DateTime> completedDialogues; // ID -> primera finalización

  UserProgress({
    required this.uid,
    required this.email,
    this.totalXp = 0,
    this.streak = 0,
    this.hearts = 5,
    this.crowns = 0,
    this.league = 'Bronce',
    DateTime? joinedAt,
    DateTime? lastActivityAt,
    Map<int, LessonProgress>? lessonsProgress,
    Map<String, DateTime>? unlockedAchievements,
    this.perfectLessons = 0,
    this.practiceCompleted = 0,
    Map<String, DateTime>? completedDialogues,
  })  : joinedAt = joinedAt ?? DateTime.now(),
        lastActivityAt = lastActivityAt ?? DateTime.now(),
        lessonsProgress = lessonsProgress ?? {},
        unlockedAchievements = unlockedAchievements ?? {},
        completedDialogues = completedDialogues ?? {};

  /// Crea una instancia desde un documento de Firestore
  factory UserProgress.fromFirestore(Map<String, dynamic> data, String uid) {
    Map<int, LessonProgress> lessons = {};
    
    if (data['lessonsProgress'] != null) {
      final lessonsData = data['lessonsProgress'] as Map<String, dynamic>;
      lessonsData.forEach((key, value) {
        lessons[int.parse(key)] = LessonProgress.fromMap(value);
      });
    }

    Map<String, DateTime> achievements = {};
    if (data['unlockedAchievements'] != null) {
      final achievementsData = data['unlockedAchievements'] as Map<String, dynamic>;
      achievementsData.forEach((key, value) {
        achievements[key] = value.toDate();
      });
    }

    Map<String, DateTime> dialogues = {};
    if (data['completedDialogues'] != null) {
      final dialoguesData = data['completedDialogues'] as Map<String, dynamic>;
      dialoguesData.forEach((key, value) {
        final date = value?.toDate();
        if (date != null) dialogues[key] = date;
      });
    }

    return UserProgress(
      uid: uid,
      email: data['email'] ?? '',
      totalXp: data['totalXp'] ?? 0,
      streak: data['streak'] ?? 0,
      hearts: data['hearts'] ?? 5,
      crowns: data['crowns'] ?? 0,
      league: data['league'] ?? 'Bronce',
      joinedAt: data['joinedAt']?.toDate() ?? DateTime.now(),
      lastActivityAt: data['lastActivityAt']?.toDate() ?? DateTime.now(),
      lessonsProgress: lessons,
      unlockedAchievements: achievements,
      perfectLessons: data['perfectLessons'] ?? 0,
      practiceCompleted: data['practiceCompleted'] ?? 0,
      completedDialogues: dialogues,
    );
  }

  /// Convierte a Map para guardar en Firestore
  Map<String, dynamic> toFirestore() {
    Map<String, dynamic> lessonsMap = {};
    lessonsProgress.forEach((key, value) {
      lessonsMap[key.toString()] = value.toMap();
    });

    Map<String, dynamic> achievementsMap = {};
    unlockedAchievements.forEach((key, value) {
      achievementsMap[key] = value;
    });

    Map<String, dynamic> dialoguesMap = {};
    completedDialogues.forEach((key, value) {
      dialoguesMap[key] = value;
    });

    return {
      'email': email,
      'totalXp': totalXp,
      'streak': streak,
      'hearts': hearts,
      'crowns': crowns,
      'league': league,
      'joinedAt': joinedAt,
      'lastActivityAt': lastActivityAt,
      'lessonsProgress': lessonsMap,
      'unlockedAchievements': achievementsMap,
      'perfectLessons': perfectLessons,
      'practiceCompleted': practiceCompleted,
      'completedDialogues': dialoguesMap,
    };
  }

  /// Crea una copia con valores actualizados
  UserProgress copyWith({
    int? totalXp,
    int? streak,
    int? hearts,
    int? crowns,
    String? league,
    DateTime? lastActivityAt,
    Map<int, LessonProgress>? lessonsProgress,
    Map<String, DateTime>? unlockedAchievements,
    int? perfectLessons,
    int? practiceCompleted,
    Map<String, DateTime>? completedDialogues,
  }) {
    return UserProgress(
      uid: uid,
      email: email,
      totalXp: totalXp ?? this.totalXp,
      streak: streak ?? this.streak,
      hearts: hearts ?? this.hearts,
      crowns: crowns ?? this.crowns,
      league: league ?? this.league,
      joinedAt: joinedAt,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      lessonsProgress: lessonsProgress ?? this.lessonsProgress,
      unlockedAchievements: unlockedAchievements ?? this.unlockedAchievements,
      perfectLessons: perfectLessons ?? this.perfectLessons,
      practiceCompleted: practiceCompleted ?? this.practiceCompleted,
      completedDialogues: completedDialogues ?? this.completedDialogues,
    );
  }

  /// Nivel derivado del XP acumulado. Los primeros tramos son cada vez más
  /// anchos; a partir del nivel 10 se sube cada 1000 XP.
  static int levelForXp(int xp) {
    if (xp < 100) return 1;
    if (xp < 300) return 2;
    if (xp < 600) return 3;
    if (xp < 1000) return 4;
    if (xp < 1500) return 5;
    if (xp < 2100) return 6;
    if (xp < 2800) return 7;
    if (xp < 3600) return 8;
    if (xp < 4500) return 9;
    return 10 + ((xp - 4500) ~/ 1000);
  }

  /// Nivel actual del usuario.
  int get level => levelForXp(totalXp);

  /// Verifica si un logro está desbloqueado
  bool isAchievementUnlocked(String achievementId) {
    return unlockedAchievements.containsKey(achievementId);
  }

  /// Verifica si un diálogo ya se completó alguna vez
  bool isDialogueCompleted(int dialogueId) {
    return completedDialogues.containsKey('$dialogueId');
  }

  /// Verifica si una lección se completó alguna vez sin errores
  bool isLessonPerfect(int lessonNumber) {
    return lessonsProgress[lessonNumber]?.isPerfect ?? false;
  }

  /// Obtiene el número de lecciones completadas
  int get completedLessonsCount {
    return lessonsProgress.entries
        .where(
          (entry) =>
              LessonData.isCourseLessonNumber(entry.key) &&
              entry.value.isCompleted,
        )
        .length;
  }

  /// Verifica si una lección está completada
  bool isLessonCompleted(int lessonNumber) {
    return lessonsProgress[lessonNumber]?.isCompleted ?? false;
  }

  /// Verifica si una lección está desbloqueada
  bool isLessonUnlocked(int lessonNumber) {
    if (lessonNumber == 1) return true; // La primera siempre está desbloqueada
    return isLessonCompleted(lessonNumber - 1);
  }

  /// Obtiene el progreso de una lección (0.0 a 1.0)
  double getLessonProgressValue(int lessonNumber) {
    return lessonsProgress[lessonNumber]?.progressPercent ?? 0.0;
  }
}

/// Progreso de una lección individual
class LessonProgress {
  final bool isCompleted;
  final int bestScore;
  final int timesCompleted;
  final double progressPercent;
  final DateTime? lastCompletedAt;

  /// True si alguna vez se completó sin ningún fallo. Es acumulativo: una
  /// repetición con errores no lo vuelve a poner en false.
  final bool isPerfect;

  LessonProgress({
    this.isCompleted = false,
    this.bestScore = 0,
    this.timesCompleted = 0,
    this.progressPercent = 0.0,
    this.lastCompletedAt,
    this.isPerfect = false,
  });

  factory LessonProgress.fromMap(Map<String, dynamic> data) {
    return LessonProgress(
      isCompleted: data['isCompleted'] ?? false,
      bestScore: data['bestScore'] ?? 0,
      timesCompleted: data['timesCompleted'] ?? 0,
      progressPercent: (data['progressPercent'] ?? 0.0).toDouble(),
      lastCompletedAt: data['lastCompletedAt']?.toDate(),
      isPerfect: data['isPerfect'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'isCompleted': isCompleted,
      'bestScore': bestScore,
      'timesCompleted': timesCompleted,
      'progressPercent': progressPercent,
      'lastCompletedAt': lastCompletedAt,
      'isPerfect': isPerfect,
    };
  }

  LessonProgress copyWith({
    bool? isCompleted,
    int? bestScore,
    int? timesCompleted,
    double? progressPercent,
    DateTime? lastCompletedAt,
    bool? isPerfect,
  }) {
    return LessonProgress(
      isCompleted: isCompleted ?? this.isCompleted,
      bestScore: bestScore ?? this.bestScore,
      timesCompleted: timesCompleted ?? this.timesCompleted,
      progressPercent: progressPercent ?? this.progressPercent,
      lastCompletedAt: lastCompletedAt ?? this.lastCompletedAt,
      isPerfect: isPerfect ?? this.isPerfect,
    );
  }
}
