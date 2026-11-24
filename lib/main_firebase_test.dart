import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'main.dart' show ApuGoApp;
import 'services/backend/firebase_test_config.dart';

Future<void> main() async {
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  if (!kDebugMode || (!kIsWeb && !android)) {
    throw UnsupportedError('Este entorno solo admite Web y Android debug.');
  }
  final options = firebaseTestOptions(
    android: android,
    apiKey: android
        ? const String.fromEnvironment('FIREBASE_TEST_ANDROID_API_KEY')
        : const String.fromEnvironment('FIREBASE_TEST_WEB_API_KEY'),
    appId: android
        ? const String.fromEnvironment('FIREBASE_TEST_ANDROID_APP_ID')
        : const String.fromEnvironment('FIREBASE_TEST_WEB_APP_ID'),
    apiBaseUrl: const String.fromEnvironment('API_BASE_URL'),
  );
  WidgetsFlutterBinding.ensureInitialized();
  final app = await Firebase.initializeApp(options: options);
  if (app.options.projectId != firebaseTestProject) {
    throw StateError('El proyecto activo no es apugo-pruebas.');
  }
  runApp(const ApuGoApp());
}
