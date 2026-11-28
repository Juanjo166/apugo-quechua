import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/backend/backend_account_repository.dart';
import '../services/backend/backend_api_client.dart';
import '../services/backend/backend_config.dart';
import '../services/backend/backend_failure.dart';
import '../services/backend/firebase_session_token_provider.dart';
import '../services/backend/prepare_account_access.dart';
import '../services/backend/teacher_access.dart';
import '../services/firestore_service.dart';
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

  @override
  void initState() {
    super.initState();
    _auth = FirebaseAuth.instance;
    _tokens = FirebaseSessionTokenProvider(_auth);
    var generation = 0;
    String? previousUid;
    _authChanges = _auth.authStateChanges().map((user) {
      if (user?.uid != previousUid) {
        generation++;
        previousUid = user?.uid;
      }
      return (user: user, generation: generation);
    });
  }

  @override
  void dispose() {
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
          .createUserProfile(user)
          .timeout(const Duration(seconds: 15)),
    );
    if (config.isEnabled) {
      await TeacherAccess()
          .refresh(RealTeachingAccess(_auth, _tokens, config), session);
    } else {
      TeacherAccess().clear();
    }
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
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final user = snapshot.data?.user;
        if (user == null) return const LoginScreen();
        return ProfileAccessGate(
          key: ValueKey((user.uid, snapshot.data!.generation)),
          prepare: () => _prepare(user),
          onSignOut: _auth.signOut,
          homeBuilder: (_) => const HomeScreen(),
        );
      },
    );
  }
}
