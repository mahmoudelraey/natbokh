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
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: p.surface,
            indicatorColor: AppColors.lime,
            height: 68,
            labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
                  fontSize: 13,
                  fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
                  color: states.contains(WidgetState.selected) ? p.text : p.muted,
                )),
            iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
                  size: 24,
                  color: states.contains(WidgetState.selected) ? AppColors.ink : p.muted,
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
