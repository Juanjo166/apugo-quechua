import 'package:duolingo_clone/services/backend/firebase_test_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('usa solo el proyecto de pruebas y deriva el numero de la app Web', () {
    final options = firebaseTestOptions(
      android: false,
      apiKey: 'demo-key',
      appId: '1:123:web:abc123',
      apiBaseUrl: firebaseTestWebApi,
    );
    expect(options.projectId, 'apugo-pruebas');
    expect(options.messagingSenderId, '123');
    expect(options.authDomain, 'apugo-pruebas.firebaseapp.com');
  });

  test('Android usa su propia app y API local del emulador', () {
    final options = firebaseTestOptions(
      android: true,
      apiKey: 'demo-key',
      appId: '1:123:android:abc123',
      apiBaseUrl: firebaseTestAndroidApi,
    );
    expect(options.projectId, 'apugo-pruebas');
    expect(options.messagingSenderId, '123');
    expect(options.authDomain, isNull);
  });

  test('rechaza una API ausente, remota o del entorno emulado', () {
    for (final url in ['', 'https://example.com', 'http://127.0.0.1:3002']) {
      expect(
        () => firebaseTestOptions(
          android: false,
          apiKey: 'demo-key',
          appId: '1:123:web:abc123',
          apiBaseUrl: url,
        ),
        throwsStateError,
      );
    }
  });

  test('rechaza API key vacia o identificador que no es Web', () {
    for (final (key, app) in [
      ('', '1:123:web:abc123'),
      ('demo-key', '1:123:android:abc123'),
    ]) {
      expect(
        () => firebaseTestOptions(
          android: false,
          apiKey: key,
          appId: app,
          apiBaseUrl: firebaseTestWebApi,
        ),
        throwsStateError,
      );
    }
  });

  test('Android rechaza app Web y loopback del navegador', () {
    for (final (app, url) in [
      ('1:123:web:abc123', firebaseTestAndroidApi),
      ('1:123:android:abc123', firebaseTestWebApi),
    ]) {
      expect(
        () => firebaseTestOptions(
          android: true,
          apiKey: 'demo-key',
          appId: app,
          apiBaseUrl: url,
        ),
        throwsStateError,
      );
    }
  });
}
