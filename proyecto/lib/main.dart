import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth_wrapper.dart';
import 'services/audio_service.dart';
import 'services/pronunciation_service.dart';
import 'services/theme_service.dart';

final themeService = ThemeService();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Android 15 dibuja la app de borde a borde; se activa en todas las
  // versiones para que el aspecto sea el mismo y cada pantalla respete la
  // muesca y la barra de gestos con SafeArea.
  if (!kIsWeb) {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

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

  // Precalienta los sombreadores del cristal líquido para que la barra
  // inferior no tenga un primer cuadro lento.
  try {
    await LiquidGlassWidgets.initialize(enablePerformanceMonitor: false);
  } catch (e) {
    debugPrint('Cristal líquido sin precalentar: $e');
  }

  runApp(LiquidGlassWidgets.wrap(
    theme: const GlassThemeData.ios27(),
    // El cristal sigue el tema claro/oscuro de la app.
    brightnessResolver: Theme.maybeBrightnessOf,
    child: const ApuGoApp(),
  ));
}

class ApuGoApp extends StatelessWidget {
  const ApuGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeService,
      builder: (context, _) {
        return MaterialApp(
          title: 'ApuGo',
          debugShowCheckedModeBanner: false,
          // Textos propios de Flutter (copiar/pegar, diálogos, calendario) en
          // español, igual que el resto de la app.
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeService.themeMode,
          home: const AuthWrapper(),
          // Pantallas sin AppBar (camino, resultados) también fijan el color
          // de los íconos de las barras del sistema.
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppTheme.overlayStyle(Theme.of(context).brightness),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
