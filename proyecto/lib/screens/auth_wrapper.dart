import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_progress.dart';
import '../services/backend/backend_account_repository.dart';
import '../services/backend/backend_api_client.dart';
import '../services/backend/backend_config.dart';
import '../services/backend/backend_failure.dart';
import '../services/backend/firebase_session_token_provider.dart';
import '../services/backend/prepare_account_access.dart';
import '../services/backend/teacher_access.dart';
import '../services/firestore_service.dart';
import '../services/offline_progress_store.dart';
import '../widgets/apugo_ui.dart';
import '../widgets/profile_access_gate.dart';
import 'auth/login_screen.dart';
import 'home/home_screen.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  late final FirebaseAuth _auth;
  late final Stream<({User? user, int generation})> _authChanges;
  late final FirebaseSessionTokenProvider _tokens;
  static const _offlineStore = OfflineProgressStore();
  StreamSubscription<UserProgress>? _progressUpdates;
  Future<void> _cacheWrites = Future.value();

  bool get _offlineEnabled =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  String get _project => _auth.app.options.projectId;

  void _enqueueCache(Future<void> Function() operation) {
    _cacheWrites = _cacheWrites.then((_) => operation()).catchError((Object _) {
      // Offline storage is optional and must not block online access.
    });
  }

  @override
  void initState() {
    super.initState();
    _auth = FirebaseAuth.instance;
    _tokens = FirebaseSessionTokenProvider(_auth);
    var generation = 0;
    String? previousUid;
    _authChanges = _auth.authStateChanges().map((user) {
      if (user?.uid != previousUid) {
        final oldUid = previousUid;
        unawaited(_progressUpdates?.cancel());
        _progressUpdates = null;
        if (_offlineEnabled && oldUid != null) {
          _enqueueCache(() => _offlineStore.remove(_project, oldUid));
        }
        generation++;
        previousUid = user?.uid;
      }
      return (user: user, generation: generation);
    });
  }

  @override
  void dispose() {
    unawaited(_progressUpdates?.cancel());
    unawaited(_tokens.dispose());
    super.dispose();
  }

  Future<void> _prepare(User user) async {
    final session = _tokens.captureSession();
    if (session == null || session.uid != user.uid) {
      throw const BackendFailure(BackendFailureKind.sessionChanged);
    }
    final config = BackendConfig.fromEnvironment();
    final repository = BackendAccountRepository(
      BackendApiClient(config: config, tokens: _tokens),
    );
    await prepareAccountAccess(
      session: session,
      tokens: _tokens,
      bootstrap: config.isEnabled ? repository.bootstrap : null,
      prepareProfile: () => FirestoreService()
          .createUserProfile(user, requireServer: _offlineEnabled)
          .timeout(const Duration(seconds: 15)),
    );
    if (config.isEnabled) {
      // El rol docente solo decide una entrada del Perfil: se resuelve en
      // segundo plano para no retrasar la pantalla de inicio.
      unawaited(TeacherAccess()
          .refresh(RealTeachingAccess(_auth, _tokens, config), session));
    } else {
      TeacherAccess().clear();
    }
    if (!mounted || !_offlineEnabled || !_tokens.isCurrent(session)) return;
    unawaited(_progressUpdates?.cancel());
    _progressUpdates =
        FirestoreService().confirmedProgressStream(user.uid).listen((progress) {
      _enqueueCache(() async {
        if (!mounted || !_tokens.isCurrent(session)) return;
        await _offlineStore.write(
            _project,
            user.uid,
            OfflineProgress(
              totalXp: progress.totalXp,
              completedLessons: progress.completedLessonsCount,
            ));
      });
    }, onError: (Object _) {});
  }

  /// Marca local de "cuenta ya preparada en este dispositivo" (inicio rápido).
  static String _knownKey(String uid) => 'apugo_cuenta_lista_$uid';

  Future<OfflineProgress?> _readOffline(String uid) async {
    final session = _tokens.captureSession();
    if (session == null || session.uid != uid) return null;
    final progress = await _offlineStore.read(_project, uid);
    return mounted && _tokens.isCurrent(session) ? progress : null;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<({User? user, int generation})>(
      stream: _authChanges,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('No pudimos comprobar tu sesion.')),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const ApuSplash();
        }
        final user = snapshot.data?.user;
        if (user == null) return const LoginScreen();
        return ProfileAccessGate(
          key: ValueKey((user.uid, snapshot.data!.generation)),
          prepare: () => _prepare(user),
          loadOfflineProgress:
              _offlineEnabled ? () => _readOffline(user.uid) : null,
          onSignOut: _auth.signOut,
          isKnownAccount: () async =>
              (await SharedPreferences.getInstance())
                  .getBool(_knownKey(user.uid)) ??
              false,
          rememberAccount: () async => (await SharedPreferences.getInstance())
              .setBool(_knownKey(user.uid), true),
          forgetAccount: () async => (await SharedPreferences.getInstance())
              .remove(_knownKey(user.uid)),
          homeBuilder: (_) =>
              HomeScreen(progress: FirestoreService().userProgressStream()),
        );
      },
    );
  }
}
