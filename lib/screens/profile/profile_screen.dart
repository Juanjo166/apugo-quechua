import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/theme/app_theme.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../main.dart' show themeService;
import '../../models/user_progress.dart';
import '../../models/achievement.dart';
import '../../widgets/achievement_unlocked_dialog.dart';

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
    final newAchievements = await _firestoreService.checkAndUnlockAchievements();
    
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
                    icon: Icon(Icons.settings_outlined, color: context.iconDefault),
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
                      const SizedBox(height: 20),
                      
                      // Avatar y nombre
                      _buildProfileHeader(username, user?.email, progress),
                      const SizedBox(height: 32),

                      // Stats en fila
                      _buildStatsRow(progress),
                      const SizedBox(height: 32),

                      // Nivel
                      _buildLevelCard(progress),
                      const SizedBox(height: 24),

                      // Logros
                      _buildAchievements(),
                      const SizedBox(height: 32),

                      // Acciones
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

  Widget _buildProfileHeader(String username, String? email, UserProgress? progress) {
    final joinDate = progress?.joinedAt ?? DateTime.now();
    final level = _calculateLevel(progress?.totalXp ?? 0);

    return Column(
      children: [
        // Avatar
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              username.isNotEmpty ? username[0].toUpperCase() : 'U',
              style: TextStyle(
                fontSize: 42,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Nombre
        Text(
          username,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 4),

        // Email
        Text(
          email ?? '',
          style: TextStyle(
            fontSize: 14,
            color: context.textSecondary,
          ),
        ),
        const SizedBox(height: 12),

        // Badges
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildBadge('Nivel $level', Icons.star_rounded, Colors.amber),
            const SizedBox(width: 8),
            _buildBadge(_formatDate(joinDate), Icons.calendar_today_rounded, Colors.grey),
          ],
        ),
      ],
    );
  }

  Widget _buildBadge(String text, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: context.subtleBg,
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
              color: context.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(UserProgress? progress) {
    return Row(
      children: [
        Expanded(child: _buildStatItem('${progress?.streak ?? 0}', 'Racha', '🔥')),
        Expanded(child: _buildStatItem('${progress?.totalXp ?? 0}', 'XP', '⚡')),
        Expanded(child: _buildStatItem('${progress?.hearts ?? 5}', 'Vidas', '❤️')),
        Expanded(child: _buildStatItem('${_getCompletedLessons(progress)}', 'Lecciones', '📚')),
      ],
    );
  }

  Widget _buildStatItem(String value, String label, String emoji) {
    return Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 24)),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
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

  Widget _buildLevelCard(UserProgress? progress) {
    final totalXp = progress?.totalXp ?? 0;
    final level = _calculateLevel(totalXp);
    final currentLevelXp = _getLevelXp(level);
    final nextLevelXp = _getLevelXp(level + 1);
    final progressInLevel = totalXp - currentLevelXp;
    final xpNeeded = nextLevelXp - currentLevelXp;
    final progressPercent = (progressInLevel / xpNeeded).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.subtleBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Nivel $level',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
              Text(
                '${(progressPercent * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 14,
                  color: context.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progressPercent,
              minHeight: 8,
              backgroundColor: context.dividerClr,
              valueColor: AlwaysStoppedAnimation(AppColors.primary),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${nextLevelXp - totalXp} XP para nivel ${level + 1}',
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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Logros',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$unlockedCount/${achievements.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Grid de logros
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 0.95,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: achievements.length.clamp(0, 6), // Mostrar solo 6
              itemBuilder: (context, index) {
                final achievement = achievements[index];
                return _buildAchievementCard(achievement);
              },
            ),
            
            // Ver todos
            if (achievements.length > 6) ...[
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () => _showAllAchievements(achievements),
                  child: Text(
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
        );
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
                color: achievement.isUnlocked ? context.textPrimary : context.textSecondary,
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
                  Icon(Icons.check_circle, 
                    color: AppColors.primary, 
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '+${achievement.rewardXp} XP',
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              )
            else
              Icon(Icons.lock_outline, 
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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                      color: achievement.isUnlocked ? Colors.amber : Colors.grey,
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
        builder: (context) => _AllAchievementsScreen(achievements: achievements),
      ),
    );
  }

  String _formatFullDate(DateTime date) {
    final months = ['Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 
                   'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'];
    return '${date.day} de ${months[date.month - 1]}, ${date.year}';
  }

  Widget _buildActions() {
    return Column(
      children: [
        _buildActionTile(
          icon: Icons.share_outlined,
          title: 'Compartir progreso',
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
          onTap: () {},
        ),
        const SizedBox(height: 8),
        _buildActionTile(
          icon: Icons.logout_rounded,
          title: 'Cerrar sesión',
          isDestructive: true,
          onTap: () => _showLogoutConfirmation(),
        ),
      ],
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: context.dividerClr),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    color: color,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, color: context.textSecondary, size: 20),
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
                    activeColor: AppColors.primary,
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
                _buildSettingItem(Icons.notifications_none_rounded, 'Notificaciones'),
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
                    activeColor: AppColors.primary,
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
            child: Text('Cancelar', style: TextStyle(color: context.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              FirebaseAuth.instance.signOut();
            },
            child: const Text('Cerrar sesión', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // Helpers
  int _calculateLevel(int xp) {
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

  int _getLevelXp(int level) {
    const levelXp = [0, 0, 100, 300, 600, 1000, 1500, 2100, 2800, 3600, 4500];
    if (level <= 10) return levelXp[level];
    return 4500 + (level - 10) * 1000;
  }

  int _getCompletedLessons(UserProgress? progress) {
    return progress?.lessonsProgress.values.where((l) => l.isCompleted).length ?? 0;
  }

  String _formatDate(DateTime date) {
    final months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
    return '${months[date.month - 1]} ${date.year}';
  }
}

// Pantalla de todos los logros
class _AllAchievementsScreen extends StatelessWidget {
  final List<Achievement> achievements;

  const _AllAchievementsScreen({required this.achievements});

  @override
  Widget build(BuildContext context) {
    final unlockedAchievements = achievements.where((a) => a.isUnlocked).toList();
    final lockedAchievements = achievements.where((a) => !a.isUnlocked).toList();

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
            ...unlockedAchievements.map((a) => _buildAchievementTile(a, context)),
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

  Widget _buildSummaryItem(BuildContext context, String value, String label, IconData icon, Color color) {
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
                    color: achievement.isUnlocked ? context.textPrimary : context.textSecondary,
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
                Icon(Icons.check_circle, color: AppColors.primary, size: 24)
              else
                Icon(Icons.lock_outline, color: context.textSecondary, size: 24),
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
