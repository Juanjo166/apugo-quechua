import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'main.dart' show ApuGoApp;
import 'screens/rewards_trial/rewards_trial_app.dart';
import 'services/backend/rewards_trial_access.dart';
import 'services/backend/rewards_trial_auth_marker_stub.dart'
    if (dart.library.js_interop) 'services/backend/rewards_trial_auth_marker_web.dart';
import 'services/backend/rewards_trial_config.dart';

Future<void> main() async {
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  if (!kDebugMode || (!kIsWeb && !android)) {
    throw UnsupportedError('El entorno demo solo admite Web y Android debug.');
  }
  final host = android ? '10.0.2.2' : '127.0.0.1';
  if (const String.fromEnvironment('API_BASE_URL') != 'http://$host:3002') {
    throw StateError('El entorno demo requiere la API local en $host:3002.');
  }
  final trial = RewardsTrialConfig.resolve(
    flag: const String.fromEnvironment('APUGO_REWARDS_TRIAL',
        defaultValue: 'false'),
    debug: kDebugMode,
    web: kIsWeb,
    android: android,
    projectId: rewardsTrialProject,
    apiBaseUrl: const String.fromEnvironment('API_BASE_URL'),
    webOrigin: kIsWeb ? Uri.base.origin : null,
  );

  WidgetsFlutterBinding.ensureInitialized();
  if (trial != null) clearRewardsTrialAuthMarker();
  if (trial != null && android) {
    final isEmulator = await const MethodChannel('apugo/rewards_trial')
        .invokeMethod<bool>('isAndroidEmulator');
    if (isEmulator != true) {
      throw UnsupportedError('El laboratorio requiere Android Emulator.');
    }
  }
  await Firebase.initializeApp(
    options: FirebaseOptions(
      apiKey: 'demo-api-key',
      appId: '1:123456789:${android ? 'android' : 'web'}:123456789abcdef',
      messagingSenderId: '123456789',
      projectId: 'demo-apugo',
      authDomain: 'demo-apugo.firebaseapp.com',
    ),
  );
  if (Firebase.app().options.projectId != 'demo-apugo') {
    throw StateError('El entorno demo no admite un proyecto Firebase real.');
  }
  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  if (trial != null) {
    final access = FirebaseRewardsTrialAccess(FirebaseAuth.instance, trial);
    runApp(RewardsTrialApp(access: access, workflow: access.workflow));
    return;
  }
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8577);
  runApp(const ApuGoApp());
}
