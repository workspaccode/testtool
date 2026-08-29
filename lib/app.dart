import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mcp_toolkit/mcp_toolkit.dart';

import 'l10n/app_localizations.dart';
import 'platform/window_setup.dart';
import 'ui/screens/agent/agent_scan_screen.dart';
import 'ui/screens/home/home_screen.dart';
import 'ui/screens/inspector/inspector_shell.dart';
import 'ui/screens/results/results_screen.dart';
import 'ui/screens/scan_progress/scan_progress_screen.dart';
import 'ui/screens/settings/settings_screen.dart';
import 'ui/screens/splash/splash_screen.dart';
import 'ui/theme/app_tokens.dart';
import 'ui/theme/theme_data.dart';
import 'ui/theme/typography.dart';

final _router = GoRouter(
  navigatorKey: MCPToolkitBinding.instance.navigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
    GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
    GoRoute(
      path: '/scanning',
      builder: (context, state) => const ScanProgressScreen(),
    ),
    GoRoute(
      path: '/results',
      builder: (context, state) => const ResultsScreen(),
    ),
    GoRoute(
      path: '/inspector',
      builder: (context, state) => const InspectorScreen(),
    ),
    GoRoute(
      path: '/agent',
      builder: (context, state) => const AgentScanScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
  ],
);

final localeProvider = StateProvider<Locale>((ref) => const Locale('en'));
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

class SecureappsApp extends ConsumerWidget {
  const SecureappsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Secureapps',
      debugShowCheckedModeBanner: false,
      theme: SecureappsTheme.light(),
      darkTheme: SecureappsTheme.dark(),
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
      builder: (context, child) {
        final locked = ref.watch(windowLockedProvider);
        return Stack(
          children: [
            child ?? const SizedBox.shrink(),
            if (locked) const _LockOverlay(),
          ],
        );
      },
    );
  }
}

class _LockOverlay extends ConsumerWidget {
  const _LockOverlay();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Positioned.fill(
      child: ClipRRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            color: Colors.black.withValues(alpha: 0.45),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: AppColors.elevated(context),
                    borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                    boxShadow: AppShadows.card(context),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        size: 48,
                        color: AppTokens.accentDark,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'App Locked',
                        style: SecureappsTypography.headingLg(
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Window controls are disabled. Unlock to continue.',
                        textAlign: TextAlign.center,
                        style: SecureappsTypography.bodyMd(
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: () =>
                            ref.read(windowLockedProvider.notifier).state =
                                false,
                        icon: const Icon(Icons.lock_open),
                        label: const Text('Unlock'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
