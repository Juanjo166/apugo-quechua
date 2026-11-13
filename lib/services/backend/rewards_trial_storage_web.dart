import 'dart:async';
import 'dart:js_interop';

import 'rewards_trial_storage_port.dart';

@JS('indexedDB')
external _Factory? get _indexedDb;

extension type _Factory(JSObject _) implements JSObject {
  external _Request open(String name, int version);
}

extension type _Request(JSObject _) implements JSObject {
  external JSAny? get result;
  external set onsuccess(JSFunction callback);
  external set onerror(JSFunction callback);
  external set onupgradeneeded(JSFunction callback);
  external set onblocked(JSFunction callback);
}

extension type _Database(JSObject _) implements JSObject {
  external _Store createObjectStore(String name);
  external _Transaction transaction(String store, String mode);
  external void close();
}

extension type _Transaction(JSObject _) implements JSObject {
  external _Store objectStore(String name);
  external set oncomplete(JSFunction callback);
  external set onabort(JSFunction callback);
  external void abort();
}

extension type _Store(JSObject _) implements JSObject {
  external _Request get(String key);
  external _Request put(String value, String key);
  external _Request delete(String key);
}

TrialJournalStorage createStorage() => IndexedDbTrialJournalStorage();

class IndexedDbTrialJournalStorage implements TrialJournalStorage {
  static const _store = 'pending';

  Future<_Database> _open() {
    final factory = _indexedDb;
    if (factory == null) throw StateError('IndexedDB no disponible.');
    final ready = Completer<_Database>();
    final request = factory.open('apugo-rewards-trial-v1', 1);
    final fail = (() {
      if (!ready.isCompleted) {
        ready.completeError(StateError('No se pudo abrir el diario.'));
      }
    }).toJS;
    request.onblocked = fail;
    request.onerror = fail;
    request.onupgradeneeded = (() {
      final db = _Database(request.result as JSObject);
      db.createObjectStore(_store);
    }).toJS;
    request.onsuccess = (() {
      final db = _Database(request.result as JSObject);
      if (ready.isCompleted) {
        db.close();
      } else {
        ready.complete(db);
      }
    }).toJS;
    return ready.future;
  }

  Future<T> _operate<T>(
      String scope, bool write, T Function(_Store, String?) action) async {
    final db = await _open();
    try {
      final result = Completer<T>();
      final tx = db.transaction(_store, write ? 'readwrite' : 'readonly');
      final store = tx.objectStore(_store);
      late T value;
      final read = store.get(scope);
      read.onsuccess = (() {
        try {
          value = action(store, (read.result as JSString?)?.toDart);
        } catch (_) {
          tx.abort();
        }
      }).toJS;
      tx.oncomplete = (() => result.complete(value)).toJS;
      tx.onabort = (() =>
          result.completeError(StateError('No se confirmo el diario.'))).toJS;
      return await result.future;
    } finally {
      db.close();
    }
  }

  @override
  Future<String?> read(String scope) =>
      _operate(scope, false, (_, current) => current);

  @override
  Future<bool> compareAndSet(
          String scope, String? expected, String? replacement) =>
      _operate(scope, true, (store, current) {
        if (current != expected) return false;
        if (replacement == null) {
          store.delete(scope);
        } else {
          store.put(replacement, scope);
        }
        return true;
      });
}
