import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/theme/app_theme.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../main.dart' show themeService;
import '../../models/user_progress.dart';
import '../../models/achievement.dart';
import '../../services/backend/teacher_access.dart';
import '../../widgets/achievement_unlocked_dialog.dart';
import '../teacher/teacher_entry_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final AudioService _audioService = AudioService();
  late Stream<UserProgress?> _userProgressStream;
  late Stream<List<Achievement>> _achievementsStream;
  bool _hasCheckedAchievements = false;

  @override
  void initState() {
    super.initState();
    _userProgressStream = _firestoreService.userProgressStream();
    _achievementsStream = _firestoreService.achievementsStream();
    _checkForNewAchievements();
  }

  Future<void> _checkForNewAchievements() async {
    if (_hasCheckedAchievements) return;
    _hasCheckedAchievements = true;

    // Verificar logros al entrar al perfil
    final newAchievements =
        await _firestoreService.checkAndUnlockAchievements();

    if (newAchievements.isNotEmpty && mounted) {
      await AchievementUnlockedDialog.showMultiple(context, newAchievements);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    String username = user?.email?.split('@')[0] ?? 'Viajero';
    if (username.isNotEmpty) {
      username = username[0].toUpperCase() + username.substring(1);
    }

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: StreamBuilder<UserProgress?>(
        stream: _userProgressStream,
        builder: (context, snapshot) {
          final progress = snapshot.data;

          return CustomScrollView(
            slivers: [
              // App Bar simple
              SliverAppBar(
                floating: true,
                backgroundColor: context.surfaceColor,
                elevation: 0,
                centerTitle: true,
                title: Text(
                  'Perfil',
                  style: TextStyle(
                    color: context.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 17,
                  ),
                ),
                actions: [
                  IconButton(
                    icon: Icon(Icons.settings_outlined,
                        color: context.iconDefault),
                    onPressed: () => _showSettings(),
                  ),
                ],
              ),

              // Contenido
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      const SizedBox(height: 16),
                      _buildProfileHeader(username, user?.email, progress),
                      const SizedBox(height: 28),
                      _buildSectionHeader(
                        'Resumen',
                        'Lo que has construido hasta ahora',
                      ),
                      const SizedBox(height: 14),
                      _buildStatsRow(progress),
                      const SizedBox(height: 28),
                      _buildSectionHeader(
                        'Nivel y progreso',
                        'Tu avance hacia el siguiente nivel',
                      ),
                      const SizedBox(height: 14),
                      _buildLevelCard(progress),
                      const SizedBox(height: 28),
                      _buildSectionHeader(
                        'Logros',
                        'Tus hitos desbloqueados y los que siguen',
                      ),
                      const SizedBox(height: 14),
                      _buildAchievements(),
                      const SizedBox(height: 28),
                      _buildSectionHeader(
                        'Acciones',
                        'Gestiona tu experiencia en la app',
                      ),
                      const SizedBox(height: 14),
                      _buildActions(),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileHeader(
      String username, String? email, UserProgress? progress) {
    final joinDate = progress?.joinedAt ?? DateTime.now();
    final level = _calculateLevel(progress?.totalXp ?? 0);
    final totalXp = progress?.totalXp ?? 0;
    final streak = progress?.streak ?? 0;
    final completedLessons = _getCompletedLessons(progress);
    final perfectLessons = progress?.perfectLessons ?? 0;
    final league = progress?.league ?? 'Bronce';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            AppColors.primaryDark,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.24 : 0.10),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(
                    username.isNotEmpty ? username[0].toUpperCase() : 'U',
                    style: const TextStyle(
                      fontSize: 34,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Nivel $level · Liga $league',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      username,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      email ?? '',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withValues(alpha: 0.84),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildBadge(
                          _formatDate(joinDate),
                          Icons.calendar_today_rounded,
                          Colors.white,
                          isOnHero: true,
                        ),
                        _buildBadge(
                          '$completedLessons lecciones',
                          Icons.menu_book_rounded,
                          Colors.white,
                          isOnHero: true,
                        ),
                        _buildBadge(
                          '$perfectLessons perfectas',
                          Icons.auto_awesome_rounded,
                          Colors.white,
                          isOnHero: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildHeroMetric(
                    '$totalXp',
                    'XP acumulado',
                    Icons.bolt_rounded,
                  ),
                ),
                Container(
                  width: 1,
                  height: 46,
                  color: Colors.white.withValues(alpha: 0.18),
                ),
                Expanded(
                  child: _buildHeroMetric(
                    '$streak dias',
                    'Racha actual',
                    Icons.local_fire_department_rounded,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroMetric(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 22),
        const SizedBox(height: 10),
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withValues(alpha: 0.82),
          ),
        ),
      ],
    );
  }

  Widget _buildBadge(
    String text,
    IconData icon,
    Color color, {
    bool isOnHero = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color:
            isOnHero ? Colors.white.withValues(alpha: 0.14) : context.subtleBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: isOnHero ? Colors.white : context.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(UserProgress? progress) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 380;
        final isNarrow = constraints.maxWidth < 430;
        final childAspectRatio = isCompact
            ? 1.02
            : isNarrow
                ? 1.12
                : 1.28;

        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: childAspectRatio,
          children: [
            _buildStatItem(
              value: '${progress?.streak ?? 0}',
              label: 'Racha',
              subtitle: 'Dias seguidos aprendiendo',
              icon: Icons.local_fire_department_rounded,
              color: Colors.orange,
              compact: isNarrow,
            ),
            _buildStatItem(
              value: '${progress?.totalXp ?? 0}',
              label: 'XP total',
              subtitle: 'Experiencia acumulada',
              icon: Icons.bolt_rounded,
              color: Colors.amber.shade700,
              compact: isNarrow,
            ),
            _buildStatItem(
              value: '${progress?.hearts ?? 5}',
              label: 'Vidas',
              subtitle: 'Intentos disponibles',
              icon: Icons.favorite_rounded,
              color: Colors.redAccent,
              compact: isNarrow,
            ),
            _buildStatItem(
              value: '${_getCompletedLessons(progress)}',
              label: 'Lecciones',
              subtitle: 'Lecciones terminadas',
              icon: Icons.menu_book_rounded,
              color: AppColors.primary,
              compact: isNarrow,
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatItem({
    required String value,
    required String label,
    required String subtitle,
    required IconData icon,
    required Color color,
    bool compact = false,
  }) {
    return Container(
      padding: EdgeInsets.all(compact ? 14 : 16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderColor.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.16 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: compact ? 36 : 40,
            height: compact ? 36 : 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: compact ? 20 : 22),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: compact ? 20 : 24,
              fontWeight: FontWeight.bold,
              color: context.textPrimary,
            ),
          ),
          SizedBox(height: compact ? 3 : 4),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11,
              color: context.textSecondary,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLevelCard(UserProgress? progress) {
    final totalXp = progress?.totalXp ?? 0;
    final level = _calculateLevel(totalXp);
    final currentLevelXp = _getLevelXp(level);
    final nextLevelXp = _getLevelXp(level + 1);
    final progressInLevel = totalXp - currentLevelXp;
    final xpNeeded = nextLevelXp - currentLevelXp;
    final progressPercent = (progressInLevel / xpNeeded).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.borderColor.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.18 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.stacked_line_chart_rounded,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nivel $level',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${nextLevelXp - totalXp} XP para nivel ${level + 1}',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${(progressPercent * 100).toInt()}%',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progressPercent,
              minHeight: 10,
              backgroundColor: context.dividerClr,
              valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildLevelFootItem(
                  '$totalXp XP',
                  'Total ganado',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildLevelFootItem(
                  '${progressInLevel.clamp(0, xpNeeded).toInt()}/$xpNeeded',
                  'Progreso de este nivel',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLevelFootItem(String value, String label) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.subtleBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: context.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAchievements() {
    return StreamBuilder<List<Achievement>>(
      stream: _achievementsStream,
      builder: (context, snapshot) {
        final achievements = snapshot.data ?? AchievementsList.all;
        final unlockedCount = achievements.where((a) => a.isUnlocked).length;
        final progressValue =
            achievements.isEmpty ? 0.0 : unlockedCount / achievements.length;

        return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                  color: context.borderColor.withValues(alpha: 0.45)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withValues(alpha: context.isDark ? 0.16 : 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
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
                            '$unlockedCount de ${achievements.length} desbloqueados',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Cada logro suma XP y marca tu progreso.',
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${(progressValue * 100).round()}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progressValue,
                    minHeight: 8,
                    backgroundColor: context.dividerClr,
                    valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
                const SizedBox(height: 18),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 0.95,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: achievements.length.clamp(0, 6),
                  itemBuilder: (context, index) {
                    final achievement = achievements[index];
                    return _buildAchievementCard(achievement);
                  },
                ),
                if (achievements.length > 6) ...[
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => _showAllAchievements(achievements),
                      child: const Text(
                        'Ver todos los logros',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ));
      },
    );
  }

  Widget _buildAchievementCard(Achievement achievement) {
    return GestureDetector(
      onTap: () => _showAchievementDetails(achievement),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: achievement.isUnlocked
              ? AppColors.primary.withValues(alpha: 0.08)
              : context.subtleBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: achievement.isUnlocked
                ? AppColors.primary.withValues(alpha: 0.3)
                : context.borderColor,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              achievement.emoji,
              style: TextStyle(
                fontSize: 22,
                color: achievement.isUnlocked ? null : Colors.grey,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              achievement.title,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: achievement.isUnlocked
                    ? context.textPrimary
                    : context.textSecondary,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            if (achievement.isUnlocked)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: AppColors.primary,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '+${achievement.rewardXp} XP',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              )
            else
              Icon(
                Icons.lock_outline,
                color: context.textSecondary,
                size: 14,
              ),
          ],
        ),
      ),
    );
  }

  void _showAchievementDetails(Achievement achievement) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: context.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.handleColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),

              // Emoji grande
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: achievement.isUnlocked
                      ? Colors.amber.withValues(alpha: 0.1)
                      : context.subtleBg,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    achievement.emoji,
                    style: TextStyle(
                      fontSize: 40,
                      color: achievement.isUnlocked ? null : Colors.grey,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Título
              Text(
                achievement.title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 8),

              // Descripción
              Text(
                achievement.description,
                style: TextStyle(
                  fontSize: 16,
                  color: context.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              // Recompensa
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: achievement.isUnlocked
                      ? Colors.green.withValues(alpha: 0.1)
                      : context.subtleBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.star,
                      color:
                          achievement.isUnlocked ? Colors.amber : Colors.grey,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      achievement.isUnlocked
                          ? '+${achievement.rewardXp} XP obtenidos'
                          : '+${achievement.rewardXp} XP recompensa',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: achievement.isUnlocked
                            ? Colors.green
                            : context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Estado
              if (achievement.isUnlocked && achievement.unlockedAt != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Desbloqueado el ${_formatFullDate(achievement.unlockedAt!)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondary,
                  ),
                ),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  void _showAllAchievements(List<Achievement> achievements) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) =>
            _AllAchievementsScreen(achievements: achievements),
      ),
    );
  }

  String _formatFullDate(DateTime date) {
    final months = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre'
    ];
    return '${date.day} de ${months[date.month - 1]}, ${date.year}';
  }

  Widget _buildActions() {
    final teacherRole = TeacherAccess().role;
    return Container(
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(24),
          border:
              Border.all(color: context.borderColor.withValues(alpha: 0.45)),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withValues(alpha: context.isDark ? 0.16 : 0.04),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            if (teacherRole != null)
              _buildActionTile(
                icon: teacherRole == 'admin'
                    ? Icons.admin_panel_settings_outlined
                    : Icons.school_outlined,
                title: teacherRole == 'admin'
                    ? 'Panel de administración'
                    : 'Panel docente',
                subtitle: 'Gestiona cuentas, grupos y evaluaciones',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TeacherEntryScreen()),
                ),
              ),
            _buildActionTile(
              icon: Icons.share_outlined,
              title: 'Compartir progreso',
              subtitle: 'Resume tus avances y compartelos',
              onTap: () {
                HapticFeedback.lightImpact();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Próximamente')),
                );
              },
            ),
            _buildActionTile(
              icon: Icons.help_outline_rounded,
              title: 'Ayuda',
              subtitle: 'Consejos y soporte de uso',
              onTap: () {},
            ),
            _buildActionTile(
              icon: Icons.logout_rounded,
              title: 'Cerrar sesión',
              subtitle: 'Salir de tu cuenta en este dispositivo',
              isDestructive: true,
              onTap: () => _showLogoutConfirmation(),
              isLast: true,
            ),
          ],
        ));
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isDestructive = false,
    bool isLast = false,
  }) {
    final color = isDestructive ? Colors.red : context.textPrimary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            border: Border(
              bottom: isLast
                  ? BorderSide.none
                  : BorderSide(color: context.dividerClr),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isDestructive
                      ? Colors.red.withValues(alpha: 0.08)
                      : AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: isDestructive ? Colors.red : AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSettings() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: context.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.handleColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 24),
                // Toggle de sonido
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _audioService.isSoundEnabled
                        ? Icons.volume_up_rounded
                        : Icons.volume_off_rounded,
                    color: context.iconDefault,
                  ),
                  title: const Text('Efectos de sonido'),
                  trailing: Switch(
                    value: _audioService.isSoundEnabled,
                    activeThumbColor: AppColors.primary,
                    onChanged: (value) async {
                      await _audioService.setSoundEnabled(value);
                      setModalState(() {});
                      setState(() {});
                      if (value) {
                        _audioService.playTap();
                      }
                    },
                  ),
                ),
                _buildSettingItem(
                    Icons.notifications_none_rounded, 'Notificaciones'),
                // Toggle de tema
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    context.isDark
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    color: context.iconDefault,
                  ),
                  title: const Text('Tema oscuro'),
                  trailing: Switch(
                    value: context.isDark,
                    activeThumbColor: AppColors.primary,
                    onChanged: (value) async {
                      await themeService.setThemeMode(
                        value ? ThemeMode.dark : ThemeMode.light,
                      );
                      setModalState(() {});
                      setState(() {});
                    },
                  ),
                ),
                _buildSettingItem(Icons.language_rounded, 'Idioma'),
                _buildSettingItem(Icons.info_outline_rounded, 'Acerca de'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingItem(IconData icon, String title) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: context.iconDefault),
      title: Text(title),
      trailing: Icon(Icons.chevron_right, color: context.textSecondary),
      onTap: () => Navigator.pop(context),
    );
  }

  void _showLogoutConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('¿Cerrar sesión?'),
        content: const Text('Tendrás que volver a iniciar sesión.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancelar',
                style: TextStyle(color: context.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              FirebaseAuth.instance.signOut();
            },
            child: const Text('Cerrar sesión',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // Helpers
  // La fórmula vive en UserProgress: el chatbot también necesita el nivel.
  int _calculateLevel(int xp) => UserProgress.levelForXp(xp);

  int _getLevelXp(int level) {
    const levelXp = [0, 0, 100, 300, 600, 1000, 1500, 2100, 2800, 3600, 4500];
    if (level <= 10) return levelXp[level];
    return 4500 + (level - 10) * 1000;
  }

  int _getCompletedLessons(UserProgress? progress) {
    return progress?.completedLessonsCount ?? 0;
  }

  String _formatDate(DateTime date) {
    final months = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic'
    ];
    return '${months[date.month - 1]} ${date.year}';
  }
}

// Pantalla de todos los logros
class _AllAchievementsScreen extends StatelessWidget {
  final List<Achievement> achievements;

  const _AllAchievementsScreen({required this.achievements});

  @override
  Widget build(BuildContext context) {
    final unlockedAchievements =
        achievements.where((a) => a.isUnlocked).toList();
    final lockedAchievements =
        achievements.where((a) => !a.isUnlocked).toList();

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        title: Text(
          'Todos los Logros',
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Resumen
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.1),
                  Colors.amber.withValues(alpha: 0.1),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  context,
                  '${unlockedAchievements.length}',
                  'Desbloqueados',
                  Icons.emoji_events,
                  Colors.amber,
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: context.dividerClr,
                ),
                _buildSummaryItem(
                  context,
                  '${lockedAchievements.length}',
                  'Por desbloquear',
                  Icons.lock_outline,
                  Colors.grey,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Logros desbloqueados
          if (unlockedAchievements.isNotEmpty) ...[
            const Text(
              'Desbloqueados',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...unlockedAchievements
                .map((a) => _buildAchievementTile(a, context)),
            const SizedBox(height: 24),
          ],

          // Logros por desbloquear
          if (lockedAchievements.isNotEmpty) ...[
            const Text(
              'Por desbloquear',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...lockedAchievements.map((a) => _buildAchievementTile(a, context)),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryItem(BuildContext context, String value, String label,
      IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildAchievementTile(Achievement achievement, BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: achievement.isUnlocked
            ? AppColors.primary.withValues(alpha: 0.05)
            : context.subtleBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: achievement.isUnlocked
              ? AppColors.primary.withValues(alpha: 0.2)
              : context.borderColor,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: achievement.isUnlocked
                  ? Colors.amber.withValues(alpha: 0.2)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                achievement.emoji,
                style: TextStyle(
                  fontSize: 24,
                  color: achievement.isUnlocked ? null : Colors.grey,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  achievement.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: achievement.isUnlocked
                        ? context.textPrimary
                        : context.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  achievement.description,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              if (achievement.isUnlocked)
                const Icon(Icons.check_circle,
                    color: AppColors.primary, size: 24)
              else
                Icon(Icons.lock_outline,
                    color: context.textSecondary, size: 24),
              const SizedBox(height: 4),
              Text(
                '+${achievement.rewardXp} XP',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: achievement.isUnlocked
                      ? AppColors.primary
                      : Colors.grey.shade400,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
