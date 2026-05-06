import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:restaurant_app/l10n/app_localizations.dart';

import 'core/theme/app_theme.dart';
import 'features/shell/main_shell.dart';
import 'features/calls/screens/calls_screen.dart';
import 'features/dashboard/screens/dashboard_screen.dart';
import 'features/kitchen/screens/kds_screen.dart';
import 'features/menu/screens/menu_screen.dart';
import 'features/orders/screens/new_order_screen.dart';
import 'features/settings/screens/settings_screen.dart';

final localeProvider = StateProvider<Locale>((ref) => const Locale('es'));
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

final _routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/dashboard',
    redirect: (context, state) => null,
    routes: [
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(path: '/dashboard', builder: (c, s) => const DashboardScreen()),
          GoRoute(path: '/kitchen', builder: (c, s) => const KdsScreen()),
          GoRoute(path: '/calls', builder: (c, s) => const CallsScreen()),
          GoRoute(path: '/menu', builder: (c, s) => const MenuScreen()),
          GoRoute(path: '/new-order', builder: (c, s) => const NewOrderScreen()),
          GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
        ],
      ),
    ],
  );
});

class RestaurantApp extends ConsumerWidget {
  const RestaurantApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(_routerProvider);
    final locale = ref.watch(localeProvider);

    return MaterialApp.router(
      title: 'D-helper Restaurant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      locale: locale,
      routerConfig: router,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es'),
        Locale('en'),
        Locale('fr'),
        Locale('ar'),
      ],
    );
  }
}
