import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          '🏆 Ranking',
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
          _buildLeaderboardList(currentUserId, limit: 10),
          _buildLeaderboardList(currentUserId, limit: 50),
        ],
      ),
    );
  }

  Widget _buildLeaderboardList(String? currentUserId, {int limit = 20}) {
    // Probar con FutureBuilder para debug
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _firestoreService.getLeaderboard(limit: limit),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: LoadingMascot(message: 'Cargando ranking...'));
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
                    onPressed: () => setState(() {}),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }

        final leaderboard = snapshot.data ?? [];

        if (leaderboard.isEmpty) {
          return const EmptyState(
            title: 'Sin participantes',
            subtitle: '¡Sé el primero en aparecer completando lecciones!',
            icon: Icons.emoji_events_outlined,
          );
        }

        // Encontrar posición del usuario actual
        int? myPosition;
        for (int i = 0; i < leaderboard.length; i++) {
          if (leaderboard[i]['uid'] == currentUserId) {
            myPosition = i + 1;
            break;
          }
        }

        return Column(
          children: [
            // Top 3 destacado (solo si hay 3 o más)
            if (leaderboard.length >= 3) 
              _buildTop3(leaderboard.take(3).toList(), currentUserId),
            
            // Mi posición (si no estoy en top 3 y hay más de 3)
            if (myPosition != null && myPosition > 3)
              _buildMyPositionCard(leaderboard[myPosition - 1], myPosition),

            // Lista de usuarios
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                // Si hay menos de 3, mostrar todos. Si hay 3+, mostrar desde el 4to
                itemCount: leaderboard.length < 3 ? leaderboard.length : leaderboard.length - 3,
                itemBuilder: (context, index) {
                  // Si hay menos de 3, el índice empieza en 0 (posición 1)
                  // Si hay 3+, el índice empieza después del top 3 (posición 4)
                  final position = leaderboard.length < 3 ? index + 1 : index + 4;
                  final user = leaderboard[position - 1];
                  final isMe = user['uid'] == currentUserId;

                  return _buildLeaderboardItem(user, position, isMe);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTop3(List<Map<String, dynamic>> top3, String? currentUserId) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            context.isDark ? Colors.amber.withOpacity(0.08) : Colors.amber.shade50,
            context.scaffoldBg,
          ],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 2do lugar
          if (top3.length > 1)
            _buildPodiumItem(top3[1], 2, currentUserId),
          // 1er lugar (más alto)
          _buildPodiumItem(top3[0], 1, currentUserId),
          // 3er lugar
          if (top3.length > 2)
            _buildPodiumItem(top3[2], 3, currentUserId),
        ],
      ),
    );
  }

  Widget _buildPodiumItem(Map<String, dynamic> user, int position, String? currentUserId) {
    final isMe = user['uid'] == currentUserId;
    final email = user['email'] as String? ?? '';
    final username = email.split('@')[0];
    final displayName = username.isNotEmpty 
        ? username[0].toUpperCase() + username.substring(1) 
        : 'Usuario';
    final xp = user['totalXp'] ?? 0;

    final colors = {
      1: Colors.amber,
      2: Colors.grey.shade400,
      3: Colors.brown.shade300,
    };

    final heights = {1: 100.0, 2: 70.0, 3: 50.0};
    final avatarSizes = {1: 50.0, 2: 40.0, 3: 35.0};
    final medals = {1: '🥇', 2: '🥈', 3: '🥉'};

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Medalla
        Text(medals[position]!, style: TextStyle(fontSize: position == 1 ? 32 : 24)),
        const SizedBox(height: 8),
        // Avatar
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
                      color: AppColors.primary.withOpacity(0.3),
                      blurRadius: 10,
                      spreadRadius: 2,
                    )
                  ]
                : null,
          ),
          child: CircleAvatar(
            radius: avatarSizes[position],
            backgroundColor: colors[position]!.withOpacity(0.2),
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
        // Nombre
        SizedBox(
          width: 80,
          child: Text(
            isMe ? '¡Tú!' : displayName,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: isMe ? AppColors.primary : context.textPrimary,
            ),
          ),
        ),
        // XP
        Text(
          '$xp XP',
          style: TextStyle(
            fontSize: 11,
            color: context.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        // Podio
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
                colors[position]!.withOpacity(0.7),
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

  Widget _buildMyPositionCard(Map<String, dynamic> user, int position) {
    final xp = user['totalXp'] ?? 0;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.1),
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
              'Tu posición actual',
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

  Widget _buildLeaderboardItem(Map<String, dynamic> user, int position, bool isMe) {
    final email = user['email'] as String? ?? '';
    final username = email.split('@')[0];
    final displayName = username.isNotEmpty 
        ? username[0].toUpperCase() + username.substring(1) 
        : 'Usuario';
    final xp = user['totalXp'] ?? 0;
    final streak = user['streak'] ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isMe ? AppColors.primary.withOpacity(0.1) : context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: isMe ? Border.all(color: AppColors.primary, width: 2) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(context.isDark ? 0.15 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Posición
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
          // Avatar
          CircleAvatar(
            radius: 20,
            backgroundColor: isMe ? AppColors.primary : (context.isDark ? Colors.grey.shade700 : Colors.grey.shade200),
            child: Text(
              displayName[0].toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isMe ? Colors.white : context.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Nombre y streak
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '$displayName (Tú)' : displayName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isMe ? AppColors.primary : context.textPrimary,
                  ),
                ),
                if (streak > 0)
                  Row(
                    children: [
                      const Icon(Icons.local_fire_department, 
                          color: Colors.orange, size: 14),
                      Text(
                        ' $streak días',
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
          // XP
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isMe 
                  ? AppColors.primary.withOpacity(0.2) 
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
