import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/firestore_service.dart';
import '../../services/course_progress_sync.dart';
import '../../widgets/loading_states.dart';
import '../../core/utils/responsive_utils.dart';

class LeaderboardScreen extends StatefulWidget {
  final bool isActive;

  const LeaderboardScreen({super.key, this.isActive = true});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  final CourseProgressSync _courseSync = CourseProgressSync();
  late final TabController _tabController;

  // Los futures se crean una sola vez. Construirlos dentro de build() lanzaba
  // una consulta nueva en cada reconstruccion (cambio de pestana, de tema, el
  // teclado...), y antes cada una descargaba la coleccion de usuarios entera.
  late Future<List<Map<String, dynamic>>> _weeklyFuture;
  late Future<List<Map<String, dynamic>>> _allTimeFuture;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadLeaderboards();
  }

  @override
  void didUpdateWidget(covariant LeaderboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _loadLeaderboards();
    }
  }

  void _loadLeaderboards() {
    // Con backend desplegado el ranking sale de PostgreSQL (SDD-009).
    if (_courseSync.isEnabled) {
      _weeklyFuture = _courseSync.ranking(weekly: true, limit: 10);
      _allTimeFuture = _courseSync.ranking(weekly: false, limit: 50);
      return;
    }
    _weeklyFuture = _firestoreService.getLeaderboard(limit: 10, weekly: true);
    _allTimeFuture = _firestoreService.getLeaderboard(limit: 50);
  }

  /// Relanza las consultas. Necesario porque, al estar cacheados los futures,
  /// un `setState` vacio ya no dispara una recarga.
  void _refresh() {
    setState(_loadLeaderboards);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int _getXpValue(Map<String, dynamic> user, {required bool weekly}) {
    return weekly ? (user['weeklyXp'] ?? 0) : (user['totalXp'] ?? 0);
  }

  /// El nombre llega ya derivado desde la coleccion publica: el email no sale
  /// del documento privado del usuario.
  String _displayNameForUser(Map<String, dynamic> user) {
    final name = (user['displayName'] as String? ?? '').trim();
    return name.isEmpty ? 'Usuario' : name;
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(208),
        child: SafeArea(
          bottom: false,
          child: ResponsiveBody(
            maxWidth: 640,
            child: Column(
              children: [
                const SizedBox(height: 18),
                const _LeagueBadges(),
                const SizedBox(height: 12),
                Text('Ranking de APUGO',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Gana XP en tus lecciones para subir posiciones',
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 8),
                TabBar(
                  controller: _tabController,
                  labelColor: context.primaryAction,
                  unselectedLabelColor: context.textSecondary,
                  labelStyle: AppFonts.caps,
                  unselectedLabelStyle: AppFonts.caps,
                  indicatorColor: context.primaryAction,
                  indicatorWeight: 3,
                  dividerColor: context.borderColor,
                  dividerHeight: 2,
                  tabs: const [
                    Tab(
                        child:
                            Text('ESTA SEMANA', semanticsLabel: 'Esta semana')),
                    Tab(child: Text('TODOS', semanticsLabel: 'Todos')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLeaderboardList(currentUserId, _weeklyFuture, weekly: true),
          _buildLeaderboardList(currentUserId, _allTimeFuture),
        ],
      ),
    );
  }

  Widget _buildLeaderboardList(
    String? currentUserId,
    Future<List<Map<String, dynamic>>> future, {
    bool weekly = false,
  }) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: LoadingMascot(message: 'Cargando ranking...'),
          );
        }

        if (snapshot.hasError) {
          return ErrorState(
            message:
                'No pudimos cargar el ranking. Revisa tu conexión e inténtalo de nuevo.',
            onRetry: _refresh,
          );
        }

        final leaderboard = snapshot.data ?? [];

        if (leaderboard.isEmpty) {
          return EmptyState(
            title: weekly ? 'Sin actividad esta semana' : 'Sin participantes',
            subtitle: weekly
                ? 'Completa una leccion o practica para aparecer en este ranking.'
                : 'Se el primero en aparecer completando lecciones.',
            icon: Icons.emoji_events_outlined,
          );
        }

        return ResponsiveBody(
          maxWidth: 640,
          child: ListView.builder(
            // El fondo suma la altura de la barra de cristal (extendBody).
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              100 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: leaderboard.length,
            itemBuilder: (context, index) {
              final user = leaderboard[index];
              final isMe = user['uid'] == currentUserId;
              return Column(children: [
                _buildLeaderboardItem(user, index + 1, isMe, weekly: weekly),
                // Zona de medallas: los tres primeros puestos.
                if (index == 2 && leaderboard.length > 3) const _ZoneDivider(),
              ]);
            },
          ),
        );
      },
    );
  }

  Widget _buildLeaderboardItem(
    Map<String, dynamic> user,
    int position,
    bool isMe, {
    required bool weekly,
  }) {
    final displayName = _displayNameForUser(user);
    final xp = _getXpValue(user, weekly: weekly);
    final streak = user['streak'] ?? 0;
    const medals = {
      1: Color(0xFFE8A317),
      2: Color(0xFF9AA7B0),
      3: Color(0xFFC0773A),
    };
    final avatarColor = AppColors.unitColors[
        displayName.codeUnits.fold<int>(0, (a, b) => a + b) %
            AppColors.unitColors.length];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMe ? context.selectedBg : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: medals[position] != null
                ? Icon(Icons.military_tech_rounded,
                    color: medals[position], size: 32)
                : Text(
                    '$position',
                    textAlign: TextAlign.center,
                    style: AppFonts.button.copyWith(
                      fontSize: 17,
                      color: context.textSecondary,
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            radius: 24,
            backgroundColor: avatarColor.withValues(alpha: 0.18),
            child: Text(
              displayName[0].toUpperCase(),
              style: AppFonts.button
                  .copyWith(fontSize: 20, letterSpacing: 0, color: avatarColor),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '$displayName (Tú)' : displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color:
                            isMe ? context.primaryAction : context.textPrimary,
                      ),
                ),
                if (streak > 0)
                  Row(
                    children: [
                      const Icon(Icons.local_fire_department_rounded,
                          color: AppColors.warning, size: 16),
                      const SizedBox(width: 2),
                      Text(
                        '$streak ${streak == 1 ? 'día' : 'días'} de racha',
                        style: AppFonts.caps.copyWith(
                            fontSize: 12,
                            letterSpacing: 0.2,
                            color: AppColors.warning),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Text(
            '$xp XP',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: isMe ? context.primaryAction : context.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Insignias de división decorativas sobre el ranking.
class _LeagueBadges extends StatelessWidget {
  const _LeagueBadges();

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF2E9E57),
      Color(0xFF7A5AC8),
      AppColors.primary,
      Color(0xFFE8A317),
      Color(0xFFE8892B),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < colors.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Container(
              width: i == 2 ? 62 : 44,
              height: i == 2 ? 62 : 44,
              decoration: BoxDecoration(
                color: i <= 2 ? colors[i] : context.subtleBg,
                borderRadius: BorderRadius.circular(i == 2 ? 18 : 14),
                border: Border.all(
                    color: i <= 2
                        ? AppColors.depth(colors[i])
                        : context.borderColor,
                    width: 3),
              ),
              child: Icon(
                i <= 2 ? Icons.emoji_events_rounded : Icons.lock_rounded,
                color: i <= 2 ? Colors.white : context.textSecondary,
                size: i == 2 ? 34 : 22,
              ),
            ),
          ),
      ],
    );
  }
}

/// Línea que separa a los tres primeros puestos del resto.
class _ZoneDivider extends StatelessWidget {
  const _ZoneDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.arrow_upward_rounded,
              color: Color(0xFF2E9E57), size: 22),
          const SizedBox(width: 8),
          Text('ZONA DE MEDALLAS',
              style: AppFonts.caps.copyWith(color: const Color(0xFF2E9E57))),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_upward_rounded,
              color: Color(0xFF2E9E57), size: 22),
        ],
      ),
    );
  }
}
