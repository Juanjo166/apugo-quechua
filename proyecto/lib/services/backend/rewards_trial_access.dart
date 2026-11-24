import 'package:firebase_auth/firebase_auth.dart';

import 'backend_account_repository.dart';
import 'backend_api_client.dart';
import 'backend_failure.dart';
import 'firebase_session_token_provider.dart';
import 'rewards_trial_api.dart';
import 'rewards_trial_config.dart';
import 'rewards_trial_storage.dart';
import 'rewards_trial_workflow.dart';
import 'session_token_provider.dart';

abstract interface class RewardsTrialAccess {
  Stream<BackendSession?> get sessions;
  Future<void> signIn(String email, String password);
  Future<void> prepare(BackendSession session);
  Future<void> signOut();
  Future<void> dispose();
}

class FirebaseRewardsTrialAccess implements RewardsTrialAccess {
  final FirebaseAuth _auth;
  final FirebaseSessionTokenProvider _tokens;
  final BackendAccountRepository _accounts;
  final RewardsTrialConfig _config;
  late final workflow = RewardsTrialWorkflow(
      RewardsTrialApi(_config, _tokens), createTrialJournalStorage());

  factory FirebaseRewardsTrialAccess(
      FirebaseAuth auth, RewardsTrialConfig config) {
    final tokens = FirebaseSessionTokenProvider(auth);
    return FirebaseRewardsTrialAccess._(
        auth,
        tokens,
        BackendAccountRepository(
            BackendApiClient(config: config.backend, tokens: tokens)),
        config);
  }

  FirebaseRewardsTrialAccess._(
      this._auth, this._tokens, this._accounts, this._config);

  @override
  Stream<BackendSession?> get sessions =>
      _auth.authStateChanges().map((_) => _tokens.captureSession());

  @override
  Future<void> signIn(String email, String password) async {
    if (!rewardsTrialIdentities.containsValue(email)) {
      throw const BackendFailure(BackendFailureKind.configuration);
    }
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<void> prepare(BackendSession session) async {
    if (!_tokens.isCurrent(session)) {
      throw const BackendFailure(BackendFailureKind.sessionChanged);
    }
    final expectedEmail = rewardsTrialIdentities[session.uid];
    if (expectedEmail == null || _auth.currentUser?.email != expectedEmail) {
      throw const BackendFailure(BackendFailureKind.accountInactive);
    }
    await _accounts.bootstrap();
    if (!_tokens.isCurrent(session)) {
      throw const BackendFailure(BackendFailureKind.sessionChanged);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> dispose() => _tokens.dispose();
}
