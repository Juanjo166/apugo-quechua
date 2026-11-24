import 'backend_failure.dart';
import 'session_token_provider.dart';

/// La API confirma la cuenta antes de tocar el perfil legado.
Future<void> prepareAccountAccess({
  required BackendSession session,
  required SessionTokenProvider tokens,
  required Future<Object?> Function()? bootstrap,
  required Future<void> Function() prepareProfile,
}) async {
  void checkSession() {
    if (!tokens.isCurrent(session)) {
      throw const BackendFailure(BackendFailureKind.sessionChanged);
    }
  }

  checkSession();
  if (bootstrap != null) {
    await bootstrap();
    checkSession();
  }
  await prepareProfile();
  checkSession();
}
