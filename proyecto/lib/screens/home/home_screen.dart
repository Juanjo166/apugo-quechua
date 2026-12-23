import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../models/user_progress.dart';
import '../../widgets/chatbot_fab.dart';
import '../learn/learn_screen.dart';
import '../practice/practice_screen.dart';
import '../leaderboard/leaderboard_screen.dart';
import '../profile/profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.pages = const [
      LearnScreen(),
      PracticeScreen(),
      LeaderboardScreen(),
      ProfileScreen(),
    ],
    this.progress,
  });

  final List<Widget> pages;

  /// Progreso real del usuario para el panel derecho y la barra lateral.
  /// Sin stream (pruebas), el panel muestra guiones.
  final Stream<UserProgress?>? progress;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  /// Una sola suscripción al progreso (el stream de Firestore admite un único
  /// oyente); la barra lateral y el panel usan el último valor recibido.
  StreamSubscription<UserProgress?>? _progressSub;
  UserProgress? _user;

  @override
  void initState() {
    super.initState();
    _progressSub = widget.progress?.listen((value) {
      if (mounted) setState(() => _user = value);
    });
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    super.dispose();
  }

  void _onTap(int index) {
    if (_selectedIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.pages.length == 4);
    final showSidebar = ResponsiveUtils.showSidebar(context);
    // El ranking se recarga al volver a su pestana.
    final pages = [
      for (final page in widget.pages)
        page is LeaderboardScreen
            ? LeaderboardScreen(isActive: _selectedIndex == 2)
            : page,
    ];

    // En tablet/desktop: usar WebLayout con sidebar
    if (showSidebar) {
      return WebLayout(
        selectedIndex: _selectedIndex,
        onNavigate: _onTap,
        floatingActionButton: const ChatbotFab(),
        user: _user,
        rightPanel: RightStatsPanel(progress: _user, onNavigate: _onTap),
        child: pages[_selectedIndex],
      );
    }

    // En móvil: barra flotante de cristal líquido (estilo iOS 27). El
    // contenido pasa por debajo (extendBody) y se refracta en la barra.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = appNavItems[_selectedIndex].color;

    return Scaffold(
      extendBody: true,
      // De borde a borde en Android: el contenido se detiene bajo la barra
      // de estado para que al desplazarse no quede debajo del reloj.
      body: SafeArea(
        bottom: false,
        child: _MobileHomePages(
          selectedIndex: _selectedIndex,
          pages: pages,
        ),
      ),
      // Flutter lo eleva automáticamente por encima de la barra inferior.
      floatingActionButton: const ChatbotFab(),
      bottomNavigationBar: GlassTabBar.bottom(
        selectedIndex: _selectedIndex,
        onTabSelected: _onTap,
        tabs: [
          for (final item in appNavItems)
            GlassTab(
              icon: Icon(item.icon, color: item.color),
              label: item.label,
              semanticLabel: item.label,
            ),
        ],
        // La gota (lente) usa el sombreador completo en Android/iOS; el
        // fondo estático de la barra va en calidad estándar para ahorrar GPU
        // y mantener 60/120 fps. En web el paquete ya usa la versión ligera.
        quality: kIsWeb ? GlassQuality.standard : GlassQuality.premium,
        backgroundQuality: GlassQuality.standard,
        selectedLabelColor:
            isDark ? Color.lerp(current, Colors.white, 0.35) : current,
        unselectedLabelColor: context.textSecondary,
        selectedLabelStyle: AppFonts.caps.copyWith(fontSize: 11),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
        labelFontSize: 11,
        // Escala al presionar la gota; el rebote al llegar lo da la física
        // de gelatina nativa del paquete (IndicatorJellyPhysics.native).
        pressScale: 1.06,
      ),
    );
  }
}

class _MobileHomePages extends StatefulWidget {
  const _MobileHomePages({required this.selectedIndex, required this.pages});

  final int selectedIndex;
  final List<Widget> pages;

  @override
  State<_MobileHomePages> createState() => _MobileHomePagesState();
}

class _MobileHomePagesState extends State<_MobileHomePages> {
  late final PageController _controller = PageController(
    initialPage: widget.selectedIndex,
    keepPage: false,
  );

  @override
  void didUpdateWidget(covariant _MobileHomePages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex &&
        _controller.hasClients) {
      // Salto directo: animar recorrería y construiría las pestañas
      // intermedias, lo que en Android se nota lento.
      _controller.jumpToPage(widget.selectedIndex);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView(
        controller: _controller,
        physics: const NeverScrollableScrollPhysics(),
        children: widget.pages,
      );
}
