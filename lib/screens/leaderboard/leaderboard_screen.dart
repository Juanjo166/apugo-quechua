import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../services/firestore_service.dart';
import '../../widgets/loading_states.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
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

  void _loadLeaderboards() {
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
      appBar: AppBar(
        title: Text(
          'Ranking',
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: context.surfaceColor,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'Esta Semana'),
            Tab(text: 'Todos'),
          ],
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
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error, color: Colors.red, size: 60),
                  const SizedBox(height: 16),
                  Text(
                    'Error: ${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _refresh,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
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

        int? myPosition;
        for (int i = 0; i < leaderboard.length; i++) {
          if (leaderboard[i]['uid'] == currentUserId) {
            myPosition = i + 1;
            break;
          }
        }

        return Column(
          children: [
            if (leaderboard.length >= 3)
              _buildTop3(
                leaderboard.take(3).toList(),
                currentUserId,
                weekly: weekly,
              ),
            if (myPosition != null && myPosition > 3)
              _buildMyPositionCard(
                leaderboard[myPosition - 1],
                myPosition,
                weekly: weekly,
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemCount: leaderboard.length < 3
                    ? leaderboard.length
                    : leaderboard.length - 3,
                itemBuilder: (context, index) {
                  final position =
                      leaderboard.length < 3 ? index + 1 : index + 4;
                  final user = leaderboard[position - 1];
                  final isMe = user['uid'] == currentUserId;

                  return _buildLeaderboardItem(
                    user,
                    position,
                    isMe,
                    weekly: weekly,
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTop3(
    List<Map<String, dynamic>> top3,
    String? currentUserId, {
    required bool weekly,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            context.isDark
                ? Colors.amber.withValues(alpha: 0.08)
                : Colors.amber.shade50,
            context.scaffoldBg,
          ],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (top3.length > 1)
            _buildPodiumItem(top3[1], 2, currentUserId, weekly: weekly),
          _buildPodiumItem(top3[0], 1, currentUserId, weekly: weekly),
          if (top3.length > 2)
            _buildPodiumItem(top3[2], 3, currentUserId, weekly: weekly),
        ],
      ),
    );
  }

  Widget _buildPodiumItem(
    Map<String, dynamic> user,
    int position,
    String? currentUserId, {
    required bool weekly,
  }) {
    final isMe = user['uid'] == currentUserId;
    final displayName = _displayNameForUser(user);
    final xp = _getXpValue(user, weekly: weekly);

    final colors = {
      1: Colors.amber,
      2: Colors.grey.shade400,
      3: Colors.brown.shade300,
    };
    final heights = {1: 100.0, 2: 70.0, 3: 50.0};
    final avatarSizes = {1: 50.0, 2: 40.0, 3: 35.0};
    final medalIcons = {
      1: Icons.emoji_events,
      2: Icons.workspace_premium,
      3: Icons.military_tech,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          medalIcons[position],
          size: position == 1 ? 32 : 24,
          color: colors[position],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: isMe ? AppColors.primary : colors[position]!,
              width: 3,
            ),
            boxShadow: isMe
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: CircleAvatar(
            radius: avatarSizes[position],
            backgroundColor: colors[position]!.withValues(alpha: 0.2),
            child: Text(
              displayName[0].toUpperCase(),
              style: TextStyle(
                fontSize: avatarSizes[position]! * 0.6,
                fontWeight: FontWeight.bold,
                color: colors[position],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 80,
          child: Text(
            isMe ? 'Tu' : displayName,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: isMe ? AppColors.primary : context.textPrimary,
            ),
          ),
        ),
        Text(
          '$xp XP',
          style: TextStyle(
            fontSize: 11,
            color: context.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: 70,
          height: heights[position],
          decoration: BoxDecoration(
            color: colors[position],
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                colors[position]!,
                colors[position]!.withValues(alpha: 0.7),
              ],
            ),
          ),
          child: Center(
            child: Text(
              '$position',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 24,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMyPositionCard(
    Map<String, dynamic> user,
    int position, {
    required bool weekly,
  }) {
    final xp = _getXpValue(user, weekly: weekly);

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '#$position',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              weekly ? 'Tu posicion semanal' : 'Tu posicion actual',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: context.textPrimary,
              ),
            ),
          ),
          Row(
            children: [
              const Icon(Icons.bolt, color: AppColors.warning, size: 20),
              Text(
                '$xp XP',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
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

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color:
            isMe ? AppColors.primary.withValues(alpha: 0.1) : context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: isMe ? Border.all(color: AppColors.primary, width: 2) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDark ? 0.15 : 0.03,
            ),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '$position',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isMe ? AppColors.primary : context.textSecondary,
              ),
            ),
          ),
          CircleAvatar(
            radius: 20,
            backgroundColor: isMe
                ? AppColors.primary
                : (context.isDark
                    ? Colors.grey.shade700
                    : Colors.grey.shade200),
            child: Text(
              displayName[0].toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isMe ? Colors.white : context.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '$displayName (Tu)' : displayName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isMe ? AppColors.primary : context.textPrimary,
                  ),
                ),
                if (streak > 0)
                  Row(
                    children: [
                      const Icon(
                        Icons.local_fire_department,
                        color: Colors.orange,
                        size: 14,
                      ),
                      Text(
                        ' $streak dias',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isMe
                  ? AppColors.primary.withValues(alpha: 0.2)
                  : context.subtleBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$xp XP',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isMe ? AppColors.primary : context.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
