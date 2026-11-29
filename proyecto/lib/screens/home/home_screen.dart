import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_utils.dart';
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

    // En móvil: usar bottom navigation bar
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final navBarColor = isDark ? AppColors.darkNavBar : AppColors.lightNavBar;
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 430;
    final isVeryCompact = screenWidth < 370;

    return Scaffold(
      body: _MobileHomePages(
        selectedIndex: _selectedIndex,
        pages: pages,
      ),
      // Flutter lo eleva automáticamente por encima de la barra inferior.
      floatingActionButton: const ChatbotFab(),
      bottomNavigationBar: SafeArea(
        minimum: EdgeInsets.fromLTRB(
          isCompact ? 10 : 14,
          0,
          isCompact ? 10 : 14,
          isCompact ? 10 : 14,
        ),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 6 : 10,
            vertical: isCompact ? 7 : 10,
          ),
          decoration: BoxDecoration(
            color: navBarColor,
            borderRadius: BorderRadius.circular(isCompact ? 24 : 28),
            border: Border.all(color: context.borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var index = 0; index < appNavItems.length; index++)
                Expanded(
                  child: _NavBarItem(
                    icon: appNavItems[index].icon,
                    label: appNavItems[index].label,
                    isSelected: _selectedIndex == index,
                    compact: isCompact,
                    veryCompact: isVeryCompact,
                    onTap: () => _onTap(index),
                  ),
                ),
            ],
          ),
        ),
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
      _controller.animateToPage(
        widget.selectedIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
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

class _NavBarItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final bool compact;
  final bool veryCompact;
  final VoidCallback onTap;

  const _NavBarItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.compact,
    required this.veryCompact,
    required this.onTap,
  });

  @override
  State<_NavBarItem> createState() => _NavBarItemState();
}

class _NavBarItemState extends State<_NavBarItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unselectedColor = context.textSecondary;
    final selectedColor = context.primaryAction;
    final buttonRadius = widget.compact ? 18.0 : 20.0;
    final itemPadding = EdgeInsets.symmetric(
      horizontal: widget.compact ? (widget.veryCompact ? 8 : 10) : 12,
      vertical: widget.compact ? 6 : 8,
    );
    final iconPadding = widget.compact ? 7.0 : 8.0;
    final selectedIconSize = widget.compact ? 23.0 : 26.0;
    final unselectedIconSize = widget.compact ? 20.0 : 23.0;
    final selectedFontSize = widget.compact ? 10.5 : 12.0;
    final unselectedFontSize = widget.compact ? 10.0 : 11.0;
    final indicatorWidth = widget.compact ? 14.0 : 18.0;
    final indicatorHeight = widget.compact ? 3.0 : 4.0;

    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(buttonRadius),
              onTap: widget.onTap,
              onHighlightChanged: (isHighlighted) {
                if (isHighlighted) {
                  _controller.forward();
                } else {
                  _controller.reverse();
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: itemPadding,
                decoration: BoxDecoration(
                  color: widget.isSelected
                      ? context.selectedBg
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(buttonRadius),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.all(iconPadding),
                      decoration: const BoxDecoration(
                        color: Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        widget.icon,
                        size: widget.isSelected
                            ? selectedIconSize
                            : unselectedIconSize,
                        color:
                            widget.isSelected ? selectedColor : unselectedColor,
                      ),
                    ),
                    SizedBox(height: widget.compact ? 3 : 4),
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      style: TextStyle(
                        fontSize: widget.isSelected
                            ? selectedFontSize
                            : unselectedFontSize,
                        fontWeight: widget.isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color:
                            widget.isSelected ? selectedColor : unselectedColor,
                      ),
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(height: widget.compact ? 3 : 4),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: widget.isSelected ? indicatorWidth : 6,
                      height: indicatorHeight,
                      decoration: BoxDecoration(
                        color: widget.isSelected
                            ? AppColors.brand
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
