import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../services/backend/backend_config.dart';
import '../../services/backend/firebase_session_token_provider.dart';
import '../../services/backend/teacher_access.dart';
import '../../services/course_progress_sync.dart';
import '../../widgets/loading_states.dart';
import '../teaching_pilot/teaching_pilot_app.dart' show TeachingWorkspace;

/// Punto de entrada del modulo docente/administracion dentro de la app real:
/// usa la sesion ya autenticada (sin cuentas sinteticas) contra el backend
/// real. El contenido reutiliza [TeachingWorkspace], compartido con el
/// laboratorio de depuracion de SDD-006/007.
class TeacherEntryScreen extends StatefulWidget {
  const TeacherEntryScreen({super.key});

  @override
  State<TeacherEntryScreen> createState() => _TeacherEntryScreenState();
}

class _TeacherEntryScreenState extends State<TeacherEntryScreen> {
  late final _tokens = FirebaseSessionTokenProvider(FirebaseAuth.instance);
  late final _access = RealTeachingAccess(
      FirebaseAuth.instance, _tokens, BackendConfig.fromEnvironment());

  @override
  void initState() {
    super.initState();
    // El profesor ve el alias del estudiante en su reporte.
    unawaited(CourseProgressSync().ensureRankingProfile());
  }

  @override
  void dispose() {
    unawaited(_tokens.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _tokens.captureSession();
    if (session == null) {
      return Scaffold(
          backgroundColor: context.scaffoldBg,
          body: const ErrorState(message: 'Tu sesión no está disponible.'));
    }
    return TeachingWorkspace(
        access: _access, session: session, synthetic: false);
  }
}
