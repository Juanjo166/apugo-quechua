import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import 'backend_failure.dart';
import 'session_token_provider.dart';

class FirebaseSessionTokenProvider implements SessionTokenProvider {
  final FirebaseAuth _auth;
  late final StreamSubscription<User?> _subscription;
  String? _uid;
  int _generation = 0;
  bool _disposed = false;

  FirebaseSessionTokenProvider(FirebaseAuth auth) : _auth = auth {
    _uid = auth.currentUser?.uid;
    _subscription =
        auth.authStateChanges().listen((user) => _observe(user?.uid));
  }

  void _observe(String? uid) {
    if (uid != _uid) {
      _uid = uid;
      _generation++;
    }
  }

  @override
  BackendSession? captureSession() {
    if (_disposed) return null;
    _observe(_auth.currentUser?.uid);
    return _uid == null ? null : BackendSession(_uid!, _generation);
  }

  @override
  bool isCurrent(BackendSession session) {
    final current = captureSession();
    return current?.uid == session.uid &&
        current?.generation == session.generation;
  }

  @override
  Future<String?> getIdToken(BackendSession session,
      {required bool forceRefresh}) async {
    if (!isCurrent(session)) {
      throw const BackendFailure(BackendFailureKind.sessionChanged);
    }
    final user = _auth.currentUser;
    if (user == null || user.uid != session.uid) {
      throw const BackendFailure(BackendFailureKind.sessionChanged);
    }
    try {
      final token = await user.getIdToken(forceRefresh);
      if (!isCurrent(session)) {
        throw const BackendFailure(BackendFailureKind.sessionChanged);
      }
      return token;
    } on FirebaseAuthException catch (error) {
      if (!isCurrent(session)) {
        throw const BackendFailure(BackendFailureKind.sessionChanged);
      }
      if ({
        'user-token-expired',
        'invalid-user-token',
        'user-disabled',
        'user-not-found'
      }.contains(error.code)) {
        throw const BackendFailure(BackendFailureKind.sessionExpired);
      }
      throw const BackendFailure(BackendFailureKind.unavailable);
    } on BackendFailure {
      rethrow;
    } catch (_) {
      throw const BackendFailure(BackendFailureKind.unavailable);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _generation++;
    await _subscription.cancel();
  }
}
