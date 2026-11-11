class BackendSession {
  final String uid;
  final int generation;

  const BackendSession(this.uid, this.generation);
}

abstract interface class SessionTokenProvider {
  BackendSession? captureSession();
  bool isCurrent(BackendSession session);
  Future<String?> getIdToken(BackendSession session,
      {required bool forceRefresh});
}
