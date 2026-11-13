abstract interface class TrialJournalStorage {
  Future<String?> read(String scope);
  Future<bool> compareAndSet(
      String scope, String? expected, String? replacement);
}
