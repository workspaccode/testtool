import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'l10n/app_localizations.dart';
import 'ui/screens/home/home_screen.dart';
import 'ui/screens/inspector/inspector_shell.dart';
import 'ui/screens/results/results_screen.dart';
import 'ui/screens/scan_progress/scan_progress_screen.dart';
import 'ui/screens/settings/settings_screen.dart';
import 'ui/theme/theme_data.dart';

final _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
    GoRoute(path: '/scanning', builder: (context, state) => const ScanProgressScreen()),
    GoRoute(path: '/results', builder: (context, state) => const ResultsScreen()),
    GoRoute(path: '/inspector', builder: (context, state) => const InspectorScreen()),
    GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen()),
  ],
);

final localeProvider = StateProvider<Locale>((ref) => const Locale('en'));
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

class VibeyardApp extends ConsumerWidget {
  const VibeyardApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Vibeyard',
      debugShowCheckedModeBanner: false,
      theme: VibeyardTheme.light(),
      darkTheme: VibeyardTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      routerConfig: _router,
    );
  }
}
