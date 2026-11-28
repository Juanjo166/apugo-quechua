import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/lesson_catalog.dart';

class OfflineProgress {
  const OfflineProgress(
      {required this.totalXp, required this.completedLessons});

  final int totalXp;
  final int completedLessons;
}

class OfflineProgressStore {
  const OfflineProgressStore();

  String _key(String project, String uid) =>
      'apuGo.offlineProgress.v1.${Uri.encodeComponent(project)}.${Uri.encodeComponent(uid)}';

  Future<OfflineProgress?> read(String project, String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.get(_key(project, uid));
    if (raw is! String) return null;

    try {
      final json = jsonDecode(raw);
      if (json is Map<String, dynamic> &&
          json['totalXp'] is int &&
          json['totalXp'] >= 0 &&
          json['completedLessons'] is int &&
          json['completedLessons'] >= 0 &&
          json['completedLessons'] <= LessonCatalog.lessonCount) {
        return OfflineProgress(
          totalXp: json['totalXp'] as int,
          completedLessons: json['completedLessons'] as int,
        );
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<void> write(
      String project, String uid, OfflineProgress progress) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(project, uid),
      jsonEncode({
        'totalXp': progress.totalXp,
        'completedLessons': progress.completedLessons,
      }),
    );
  }

  Future<void> remove(String project, String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(project, uid));
  }
}
