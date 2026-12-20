import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/achievement.dart';
import '../models/user_progress.dart';

/// Insignia ilustrada de un logro: placa redondeada con degradado del color
/// de su categoría, ícono blanco y borde inferior "táctil". Reemplaza a los
/// emojis para que los logros tengan un estilo propio y uniforme.
class AchievementBadge extends StatelessWidget {
  const AchievementBadge({
    super.key,
    required this.achievement,
    this.size = 64,
    this.unlocked,
  });

  final Achievement achievement;
  final double size;

  /// Fuerza el estado; por defecto usa `achievement.isUnlocked`.
  final bool? unlocked;

  static const _icons = <String, IconData>{
    'first_lesson': Icons.flag_rounded,
    'lessons_5': Icons.menu_book_rounded,
    'lessons_10': Icons.auto_stories_rounded,
    'lessons_20': Icons.school_rounded,
    'streak_3': Icons.local_fire_department_rounded,
    'streak_7': Icons.whatshot_rounded,
    'streak_14': Icons.bolt_rounded,
    'streak_30': Icons.workspace_premium_rounded,
    'xp_100': Icons.star_rounded,
    'xp_500': Icons.stars_rounded,
    'xp_1000': Icons.psychology_rounded,
    'xp_5000': Icons.military_tech_rounded,
    'perfect_3': Icons.verified_rounded,
    'practice_5': Icons.fitness_center_rounded,
  };

  /// Color de la categoría del logro.
  static Color colorOf(AchievementType type) => switch (type) {
        AchievementType.lessons ||
        AchievementType.firstLesson =>
          AppColors.primary,
        AchievementType.streak => const Color(0xFFE8892B),
        AchievementType.xp => const Color(0xFFE8A317),
        AchievementType.perfectScore => const Color(0xFF2E9E57),
        AchievementType.practice => const Color(0xFF7A5AC8),
        AchievementType.firstWeek => const Color(0xFFE5484D),
      };

  static IconData iconOf(Achievement a) =>
      _icons[a.id] ?? Icons.emoji_events_rounded;

  /// Valor actual del usuario frente a la meta del logro (mismas reglas que
  /// `FirestoreService.checkAndUnlockAchievements`).
  static int currentValue(Achievement a, UserProgress? p) {
    if (p == null) return 0;
    return switch (a.type) {
      AchievementType.firstLesson ||
      AchievementType.lessons =>
        p.completedLessonsCount,
      AchievementType.streak => p.streak,
      AchievementType.xp => p.totalXp,
      AchievementType.perfectScore => p.perfectLessons,
      AchievementType.practice => p.practiceCompleted,
      AchievementType.firstWeek => DateTime.now().difference(p.joinedAt).inDays,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isUnlocked = unlocked ?? achievement.isUnlocked;
    // Bloqueado: el mismo color de la categoría, atenuado hacia la superficie.
    final surface = context.isDark
        ? AppColors.darkSurfaceHighest
        : AppColors.lightSurfaceHigh;
    final base = isUnlocked
        ? colorOf(achievement.type)
        : Color.lerp(colorOf(achievement.type), surface, 0.55)!;
    final iconColor =
        isUnlocked ? Colors.white : Colors.white.withValues(alpha: 0.75);
    final radius = BorderRadius.circular(size * 0.26);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(base, Colors.white, 0.22)!, base],
            ),
            boxShadow: [
              BoxShadow(
                  color: AppColors.depth(base), offset: Offset(0, size * 0.07)),
            ],
          ),
          child: Stack(alignment: Alignment.center, children: [
            // Brillo diagonal para dar volumen a la placa.
            Positioned(
              top: size * 0.08,
              left: size * 0.1,
              child: Container(
                width: size * 0.28,
                height: size * 0.1,
                decoration: BoxDecoration(
                  color:
                      Colors.white.withValues(alpha: isUnlocked ? 0.35 : 0.2),
                  borderRadius: BorderRadius.circular(size),
                ),
              ),
            ),
            Icon(iconOf(achievement), color: iconColor, size: size * 0.52),
          ]),
        ),
        if (!isUnlocked)
          Positioned(
            right: -size * 0.08,
            bottom: -size * 0.08,
            child: Container(
              width: size * 0.38,
              height: size * 0.38,
              decoration: BoxDecoration(
                color: context.cardColor,
                shape: BoxShape.circle,
                border: Border.all(color: context.borderColor, width: 2),
              ),
              child: Icon(Icons.lock_rounded,
                  size: size * 0.2, color: context.textSecondary),
            ),
          ),
      ]),
    );
  }
}
