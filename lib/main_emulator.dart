import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'main.dart' show ApuGoApp;

Future<void> main() async {
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  if (!kDebugMode || (!kIsWeb && !android)) {
    throw UnsupportedError('El entorno demo solo admite Web y Android debug.');
  }
  final host = android ? '10.0.2.2' : '127.0.0.1';
  if (const String.fromEnvironment('API_BASE_URL') != 'http://$host:3002') {
    throw StateError('El entorno demo requiere la API local en $host:3002.');
  }

  WidgetsFlutterBinding.ensureInitialized();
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
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8577);
  runApp(const ApuGoApp());
}
