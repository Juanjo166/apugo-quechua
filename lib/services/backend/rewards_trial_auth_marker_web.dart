import 'dart:js_interop';

@JS('sessionStorage')
external _SessionStorage get _sessionStorage;

extension type _SessionStorage(JSObject _) implements JSObject {
  external void removeItem(String key);
}

void clearRewardsTrialAuthMarker() {
  // FlutterFire restores this marker only on localhost, not on 127.0.0.1.
  _sessionStorage.removeItem('[DEFAULT]-firebaseEmulatorOrigin');
}
