import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'theme.dart';

/// Bottom navigation: الرئيسية · وصفاتي · المفضلة · المزيد.
/// Each tab keeps its own scroll position and state while switching.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
    (Icons.menu_book_outlined, Icons.menu_book_rounded, 'وصفاتي'),
    (Icons.favorite_border_rounded, Icons.favorite_rounded, 'المفضلة'),
    (Icons.more_horiz_rounded, Icons.more_horiz_rounded, 'المزيد'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(top: BorderSide(color: p.border)),
          boxShadow: p.isDark ? null : const [BoxShadow(color: Color(0x0D172033), blurRadius: 20, offset: Offset(0, -4))],
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: p.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            indicatorColor: p.accent,
            indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            height: 70,
            labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
                  fontSize: 12,
                  fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
                  color: states.contains(WidgetState.selected) ? p.limeText : p.faint,
                )),
            iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
                  size: 24,
                  color: states.contains(WidgetState.selected) ? AppColors.ink : p.faint,
                )),
          ),
          child: NavigationBar(
            selectedIndex: shell.currentIndex,
            // Tapping the open tab again goes back to its first page.
            onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: [
              for (final (icon, selected, label) in _tabs)
                NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: label),
            ],
          ),
        ),
      ),
    );
  }
}
