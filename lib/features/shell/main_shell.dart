import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  static const _tabs = [
    (path: '/dashboard', icon: Icons.dashboard_outlined, label: 'Dashboard'),
    (path: '/kitchen', icon: Icons.restaurant_outlined, label: 'Cocina'),
    (path: '/calls', icon: Icons.phone_in_talk_outlined, label: 'Llamada'),
    (path: '/new-order', icon: Icons.add_circle_outline, label: 'Pedido'),
    (path: '/menu', icon: Icons.menu_book_outlined, label: 'Menú'),
    (path: '/settings', icon: Icons.settings_outlined, label: 'Ajustes'),
  ];

  int _currentIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final i = _tabs.indexWhere((t) => location.startsWith(t.path));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final index = _currentIndex(context);
    return Scaffold(
      body: child,
      bottomNavigationBar: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = MediaQuery.of(context).size.width < 500;
          return NavigationBar(
            selectedIndex: index,
            labelBehavior: narrow
                ? NavigationDestinationLabelBehavior.onlyShowSelected
                : NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (i) => context.go(_tabs[i].path),
            destinations: _tabs
                .map((t) => NavigationDestination(icon: Icon(t.icon), label: t.label))
                .toList(),
          );
        },
      ),
    );
  }
}
