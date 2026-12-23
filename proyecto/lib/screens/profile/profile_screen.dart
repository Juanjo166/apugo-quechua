import 'package:flutter/material.dart';
import '../../widgets/achievement_badge.dart';
import '../../widgets/apugo_ui.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/theme/app_theme.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../main.dart' show themeService;
import '../../models/user_progress.dart';
import '../../models/achievement.dart';
import '../../services/backend/backend_config.dart';
import '../../services/backend/teacher_access.dart';
import '../../widgets/achievement_unlocked_dialog.dart';
import '../teacher/teacher_entry_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserProgress? _lastProgress;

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
          _lastProgress = progress;

          return CustomScrollView(
            slivers: [
              // App Bar simple
              SliverAppBar(
                floating: true,
                backgroundColor: context.scaffoldBg,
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
                      Divider(color: context.borderColor, thickness: 2),
                      const SizedBox(height: 20),
                      _buildSectionHeader('Estadísticas'),
                      const SizedBox(height: 12),
                      _buildStatsRow(progress),
                      const SizedBox(height: 28),
                      _buildSectionHeader('Nivel'),
                      const SizedBox(height: 12),
                      _buildLevelCard(progress),
                      const SizedBox(height: 28),
                      _buildAchievements(progress),
                      const SizedBox(height: 28),
                      _buildSectionHeader('Cuenta'),
                      const SizedBox(height: 12),
                      _buildActions(),
                      // Espacio para que el botón del Tutor IA no tape la última fila.
                      // Espacio para el botón flotante y la barra de cristal.
                      SizedBox(
                        height: 112 + MediaQuery.paddingOf(context).bottom,
                      ),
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

  Widget _buildSectionHeader(String title,
      {String? action, VoidCallback? onAction}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(action,
                style: AppFonts.caps.copyWith(
                    color: context.isDark
                        ? AppColors.darkPrimary
                        : AppColors.primary)),
          ),
      ],
    );
  }

  Widget _buildProfileHeader(
      String username, String? email, UserProgress? progress) {
    final text = Theme.of(context).textTheme;
    final joinDate = progress?.joinedAt ?? DateTime.now();
    final level = _calculateLevel(progress?.totalXp ?? 0);
    final completedLessons = _getCompletedLessons(progress);
    final perfectLessons = progress?.perfectLessons ?? 0;
    final league = progress?.league ?? 'Bronce';

    final initial = username.isNotEmpty ? username[0].toUpperCase() : 'U';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Portada de color con el avatar, al estilo de los perfiles de los
        // cursos gamificados.
        Container(
          height: 170,
          decoration: BoxDecoration(
            color: context.isDark
                ? AppColors.primaryDark.withValues(alpha: 0.55)
                : AppColors.brandTint,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: context.borderColor, width: 2),
          ),
          child: Stack(children: [
            Positioned(
              right: -20,
              bottom: -30,
              child: Icon(Icons.landscape_rounded,
                  size: 160, color: AppColors.primary.withValues(alpha: 0.18)),
            ),
            Center(
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary,
                  border: Border.all(color: Colors.white, width: 5),
                  boxShadow: const [
                    BoxShadow(
                        color: AppColors.primaryDark, offset: Offset(0, 5)),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(initial,
                    style: text.displayMedium?.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(username,
            style: text.headlineLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(email ?? '', style: text.bodyMedium),
        const SizedBox(height: 2),
        Text(
          'Aprendiendo quechua chanka desde ${_formatDate(joinDate)}',
          style: text.bodyMedium?.copyWith(color: context.textPrimary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _buildBadge('Nivel $level · Liga $league',
                Icons.workspace_premium_rounded, const Color(0xFFE8A317)),
            _buildBadge(
                completedLessons == 1
                    ? '1 lección'
                    : '$completedLessons lecciones',
                Icons.menu_book_rounded,
                context.primaryAction),
            _buildBadge(
                perfectLessons == 1
                    ? '1 perfecta'
                    : '$perfectLessons perfectas',
                Icons.auto_awesome_rounded,
                const Color(0xFF2E9E57)),
          ],
        ),
      ],
    );
  }

  Widget _buildBadge(
    String text,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.base),
        border: Border.all(color: context.borderColor, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(text,
              style: AppFonts.caps.copyWith(
                  fontSize: 12,
                  letterSpacing: 0.3,
                  color: context.textPrimary)),
        ],
      ),
    );
  }

  Widget _buildStatsRow(UserProgress? progress) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 430;
        final dark = context.isDark;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: AppSpacing.md,
          mainAxisSpacing: AppSpacing.md,
          childAspectRatio: isNarrow ? 2.2 : 3.0,
          children: [
            _buildStatItem(
              value: '${progress?.streak ?? 0}',
              label: 'días de racha',
              icon: Icons.local_fire_department_rounded,
              color: AppColors.warning,
              tint: dark ? const Color(0xFF3D2A0A) : AppColors.streakContainer,
              featured: (progress?.streak ?? 0) > 0,
            ),
            _buildStatItem(
              value: '${progress?.totalXp ?? 0}',
              label: 'XP totales',
              icon: Icons.bolt_rounded,
              color: const Color(0xFFE8A317),
              tint: context.selectedBg,
            ),
            _buildStatItem(
              value: progress?.league ?? 'Bronce',
              label: 'División actual',
              icon: Icons.shield_rounded,
              color: const Color(0xFFB87333),
              tint: dark
                  ? AppColors.error.withValues(alpha: 0.18)
                  : AppColors.errorContainer,
            ),
            _buildStatItem(
              value: '${_getCompletedLessons(progress)}',
              label: 'lecciones terminadas',
              icon: Icons.menu_book_rounded,
              color: AppColors.primary,
              tint:
                  dark ? const Color(0xFF6E3900) : AppColors.tertiaryContainer,
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatItem({
    required String value,
    required String label,
    required IconData icon,
    required Color color,
    required Color tint,
    bool featured = false,
  }) {
    final text = Theme.of(context).textTheme;
    // La racha va destacada con relleno de color, como el contador principal.
    final fg = featured ? Colors.white : context.textPrimary;
    // Se lee como una sola frase, p. ej. «210 XP totales».
    return Semantics(
        container: true,
        label: '$value $label',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: featured ? color : context.cardColor,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
                color: featured ? AppColors.depth(color) : context.borderColor,
                width: 2),
          ),
          child: Row(
            children: [
              Icon(icon, color: featured ? Colors.white : color, size: 30),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: text.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700, color: fg),
                      ),
                    ),
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                            color: featured
                                ? Colors.white.withValues(alpha: 0.9)
                                : context.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
        ));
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
        color: context.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: context.borderColor, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Escudo de nivel con el número dentro.
              Container(
                width: 56,
                height: 56,
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF7A5AC8), Color(0xFF5E3FAF)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(color: Color(0xFF452C8A), offset: Offset(0, 4)),
                  ],
                ),
                alignment: Alignment.center,
                child: Text('$level',
                    style: const TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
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
          ApuProgressBar(
              value: progressPercent,
              height: 16,
              color: const Color(0xFF7A5AC8)),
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
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: context.borderColor, width: 2),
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

  Widget _buildAchievements(UserProgress? progress) {
    return StreamBuilder<List<Achievement>>(
      stream: _achievementsStream,
      builder: (context, snapshot) {
        final achievements = snapshot.data ?? AchievementsList.all;
        final unlockedCount = achievements.where((a) => a.isUnlocked).length;
        // Primero los que están en camino (más cerca de la meta), luego los
        // ya obtenidos: así la lista corta muestra qué sigue.
        double ratio(Achievement a) =>
            (AchievementBadge.currentValue(a, progress) / a.targetValue)
                .clamp(0.0, 1.0);
        final pending = achievements.where((a) => !a.isUnlocked).toList()
          ..sort((x, y) => ratio(y).compareTo(ratio(x)));
        final shown = [
          ...pending,
          ...achievements.where((a) => a.isUnlocked),
        ].take(4).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSectionHeader(
              'Logros  ·  $unlockedCount/${achievements.length}',
              action: 'VER TODOS',
              onAction: () => _showAllAchievements(achievements),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(AppRadii.lg),
                border: Border.all(color: context.borderColor, width: 2),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < shown.length; i++)
                    AchievementRow(
                      achievement: shown[i],
                      progress: progress,
                      showDivider: i < shown.length - 1,
                      onTap: () => _showAchievementDetails(shown[i]),
                    ),
                ],
              ),
            ),
          ],
        );
      },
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

              AchievementBadge(achievement: achievement, size: 96),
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
                      ? AppColors.success.withValues(alpha: 0.1)
                      : context.subtleBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.star,
                      color: achievement.isUnlocked
                          ? AppColors.tertiary
                          : Colors.grey,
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
                            ? AppColors.success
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
        builder: (context) => _AllAchievementsScreen(
            achievements: achievements, progress: _lastProgress),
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

  /// Las clases solo existen cuando la app se compiló con la API.
  static final bool _classesEnabled = () {
    try {
      return BackendConfig.fromEnvironment().isEnabled;
    } catch (_) {
      return false;
    }
  }();

  Widget _buildActions() {
    final teacherRole = TeacherAccess().role;
    return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: context.borderColor, width: 2),
        ),
        child: Column(
          children: [
            // SDD-011: con backend, cualquier cuenta puede elegir ser
            // profesor o estudiante; el administrador conserva su panel.
            if (teacherRole != null || _classesEnabled)
              _buildActionTile(
                icon: switch (teacherRole) {
                  'admin' => Icons.admin_panel_settings_outlined,
                  'teacher' => Icons.school_outlined,
                  'student' => Icons.backpack_outlined,
                  _ => Icons.groups_outlined,
                },
                title: switch (teacherRole) {
                  'admin' => 'Panel de administración',
                  'teacher' => 'Mis clases (profesor)',
                  'student' => 'Mis clases (estudiante)',
                  _ => 'Clases: profesor o estudiante',
                },
                subtitle: switch (teacherRole) {
                  'admin' => 'Gestiona cuentas, grupos y auditoría',
                  'teacher' => 'Crea clases, evaluaciones y comparte su código',
                  'student' => 'Únete con un código y resuelve evaluaciones',
                  _ => 'Elige tu rol para crear o unirte a una clase',
                },
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(
                        builder: (_) => const TeacherEntryScreen()))
                    .then((_) {
                  if (mounted) setState(() {});
                }),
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
    final color = isDestructive ? AppColors.error : context.textPrimary;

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
                  : BorderSide(color: context.borderColor, width: 2),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isDestructive
                      ? AppColors.error.withValues(alpha: 0.08)
                      : AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: isDestructive ? AppColors.error : AppColors.primary,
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
                  leading: _settingIcon(
                      _audioService.isSoundEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      const Color(0xFF00A6C8)),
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
                _buildSettingItem(Icons.notifications_rounded, 'Notificaciones',
                    const Color(0xFFE8892B),
                    value: 'Próximamente'),
                // Toggle de tema
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _settingIcon(
                      context.isDark
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_rounded,
                      const Color(0xFF7A5AC8)),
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
                _buildSettingItem(
                    Icons.language_rounded, 'Idioma', const Color(0xFF2E9E57),
                    value: 'Español'),
                _buildSettingItem(
                  Icons.info_rounded,
                  'Acerca de',
                  const Color(0xFF5B7083),
                  onTap: () {
                    Navigator.pop(context);
                    showAboutDialog(
                      context: this.context,
                      applicationName: 'ApuGO',
                      applicationLegalese:
                          'Aprende quechua chanka con lecciones cortas, '
                          'diálogos y un tutor con IA.',
                      applicationIcon: Image.asset(
                          'assets/images/apugo_logo.png',
                          width: 48,
                          height: 48),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Ícono de ajuste sobre una placa del color de la opción.
  Widget _settingIcon(IconData icon, Color color) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
                color: AppColors.depth(color), offset: const Offset(0, 3)),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      );

  /// Fila de ajustes. Sin [onTap] muestra solo su [value] (no es tocable),
  /// para no ofrecer opciones que todavía no hacen nada.
  Widget _buildSettingItem(IconData icon, String title, Color color,
      {String? value, VoidCallback? onTap}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _settingIcon(icon, color),
      title: Text(title),
      trailing: onTap != null
          ? Icon(Icons.chevron_right, color: context.textSecondary)
          : Text(value ?? '',
              style: TextStyle(
                  color: context.textSecondary, fontWeight: FontWeight.w600)),
      onTap: onTap,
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
                style: TextStyle(color: AppColors.error)),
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
  final UserProgress? progress;

  const _AllAchievementsScreen({required this.achievements, this.progress});

  @override
  Widget build(BuildContext context) {
    final unlockedAchievements =
        achievements.where((a) => a.isUnlocked).toList();
    final lockedAchievements =
        achievements.where((a) => !a.isUnlocked).toList();

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: context.scaffoldBg,
        elevation: 0,
        title: Text(
          'Logros',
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
              color: context.cardColor,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: context.borderColor, width: 2),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  context,
                  '${unlockedAchievements.length}',
                  'Desbloqueados',
                  Icons.emoji_events_rounded,
                  const Color(0xFFE8A317),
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
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: context.borderColor, width: 2),
      ),
      child: AchievementRow(achievement: achievement, progress: progress),
    );
  }
}

/// Fila de logro al estilo de los perfiles gamificados: insignia ilustrada,
/// título, descripción y barra de avance hacia la meta.
class AchievementRow extends StatelessWidget {
  const AchievementRow({
    super.key,
    required this.achievement,
    required this.progress,
    this.showDivider = false,
    this.onTap,
  });

  final Achievement achievement;
  final UserProgress? progress;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final target = achievement.targetValue;
    final current = achievement.isUnlocked
        ? target
        : AchievementBadge.currentValue(achievement, progress).clamp(0, target);
    final color = AchievementBadge.colorOf(achievement.type);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(bottom: BorderSide(color: context.borderColor, width: 2))
              : null,
        ),
        child: Row(
          children: [
            AchievementBadge(achievement: achievement, size: 64),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(achievement.title,
                          style: text.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    Text('+${achievement.rewardXp} XP',
                        style: AppFonts.caps.copyWith(
                            fontSize: 12, color: const Color(0xFFE8A317))),
                  ]),
                  const SizedBox(height: 2),
                  Text(achievement.description, style: text.bodyMedium),
                  const SizedBox(height: 10),
                  if (achievement.isUnlocked)
                    Row(children: [
                      Icon(Icons.check_circle_rounded, size: 18, color: color),
                      const SizedBox(width: 6),
                      Text('OBTENIDO',
                          style: AppFonts.caps
                              .copyWith(fontSize: 12, color: color)),
                    ])
                  else
                    Row(children: [
                      Expanded(
                        child: ApuProgressBar(
                            value: current / target, height: 14, color: color),
                      ),
                      const SizedBox(width: 10),
                      Text('$current/$target',
                          style: text.labelMedium
                              ?.copyWith(color: context.textSecondary)),
                    ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
