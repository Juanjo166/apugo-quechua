import 'package:flutter/services.dart';

import 'rewards_trial_storage_port.dart';

TrialJournalStorage createStorage() => AndroidTrialJournalStorage();

class AndroidTrialJournalStorage implements TrialJournalStorage {
  static const _channel = MethodChannel('apugo/rewards_trial');

  @override
  Future<String?> read(String scope) =>
      _channel.invokeMethod<String>('journalRead', {'scope': scope});

  @override
  Future<bool> compareAndSet(
          String scope, String? expected, String? replacement) async =>
      (await _channel.invokeMethod<bool>('journalCompareAndSet', {
        'scope': scope,
        'expected': expected,
        'replacement': replacement
      })) ==
      true;
}
