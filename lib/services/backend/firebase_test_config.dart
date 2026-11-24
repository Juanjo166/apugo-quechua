import 'package:firebase_core/firebase_core.dart';

const firebaseTestProject = 'apugo-pruebas';
const firebaseTestWebApi = 'http://127.0.0.1:3003';
const firebaseTestAndroidApi = 'http://10.0.2.2:3003';

FirebaseOptions firebaseTestOptions({
  required String apiKey,
  required String appId,
  required String apiBaseUrl,
  required bool android,
}) {
  final expectedApi = android ? firebaseTestAndroidApi : firebaseTestWebApi;
  if (apiBaseUrl != expectedApi) {
    throw StateError('La prueba requiere NestJS local en $expectedApi.');
  }
  final platform = android ? 'android' : 'web';
  final app = RegExp(r'^1:([0-9]+):(web|android):[0-9a-f]+$').firstMatch(appId);
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(apiKey) || app?.group(2) != platform) {
    throw StateError('Indica apiKey y appId de la app $platform de apugo-pruebas.');
  }
  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: app!.group(1)!,
    projectId: firebaseTestProject,
    authDomain: android ? null : '$firebaseTestProject.firebaseapp.com',
  );
}
