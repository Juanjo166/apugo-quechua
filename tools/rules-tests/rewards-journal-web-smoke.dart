import 'dart:js_interop';

import 'package:duolingo_clone/services/backend/rewards_trial_auth_marker_web.dart';
import 'package:duolingo_clone/services/backend/rewards_trial_storage_web.dart';

@JS('sessionStorage')
external _SessionStorage get _sessionStorage;

extension type _SessionStorage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

@JS('location.search')
external String get search;
@JS('location.replace')
external void replace(String url);
@JS('fetch')
external JSPromise<JSAny?> fetch(String url);

Future<void> main() async {
  try {
    final first = createStorage();
    final second = createStorage();
    const scope = 'synthetic-browser-owner';
    const marker = '[DEFAULT]-firebaseEmulatorOrigin';
    if (search.isEmpty) {
      _sessionStorage.setItem(marker, 'http://127.0.0.1:9099');
      _sessionStorage.setItem('unrelated', 'keep');
      final writes = await Future.wait([
        first.compareAndSet(scope, null, 'first'),
        second.compareAndSet(scope, null, 'second'),
      ]);
      if (writes[0] == writes[1]) {
        throw StateError('La reserva no fue exclusiva.');
      }
      replace('?winner=${writes[0] ? 'first' : 'second'}');
      return;
    }
    if (_sessionStorage.getItem(marker) == null) {
      throw StateError('La marca de Auth no sobrevivio a la recarga.');
    }
    clearRewardsTrialAuthMarker();
    if (_sessionStorage.getItem(marker) != null ||
        _sessionStorage.getItem('unrelated') != 'keep') {
      throw StateError('No se limpio exclusivamente la marca de Auth.');
    }
    final expected = Uri(query: search.substring(1)).queryParameters['winner'];
    if (expected == null ||
        await first.read(scope) != expected ||
        await second.read('synthetic-browser-peer') != null ||
        await second.compareAndSet(scope, 'stale', 'wrong') ||
        !await first.compareAndSet(scope, expected, null) ||
        await second.read(scope) != null) {
      throw StateError('La recarga no conservo la reserva esperada.');
    }
    await fetch('/ok').toDart;
  } catch (_) {
    await fetch('/fail').toDart;
  }
}
