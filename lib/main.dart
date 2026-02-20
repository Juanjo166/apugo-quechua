import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth_wrapper.dart';
import 'services/audio_service.dart';
import 'services/pronunciation_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Inicializar Firebase con opciones de plataforma
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Inicializar servicios de audio (con manejo para web)
  try {
    await AudioService().init();
    await PronunciationService().init();
  } catch (e) {
    debugPrint('Error inicializando servicios de audio: $e');
    // En web, algunos servicios de audio pueden no estar disponibles
  }
  
  runApp(const ApuGoApp());
}

class ApuGoApp extends StatelessWidget {
  const ApuGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ApuGo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system, // Se adapta al sistema
      home: const AuthWrapper(),
    );
  }
}