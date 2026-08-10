import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../theme/macos_tokens.dart';
import '../../theme/typography.dart';

/// Splash screen — shown on app launch for ~15 seconds while loading.
///
/// Behaviour:
/// - Displays project info + animated engine checklist.
/// - Auto-navigates to `/` (home) after 15s.
/// - Hard timeout at 25s (if loading took longer than expected, force
///   navigation regardless).
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  static const _loadingDuration = Duration(seconds: 15);
  static const _hardTimeout = Duration(seconds: 25);

  late final AnimationController _progressCtrl;
  late final AnimationController _shieldCtrl;
  int _currentEngineIndex = 0;
  bool _timedOut = false;

  static const _engineDisplay = <_EngineInfo>[
    _EngineInfo('SCA · Pubspec', 'Dependency vulnerability scan via OSV.dev', Icons.inventory_2_outlined),
    _EngineInfo('SCA · License', 'License compliance check (GPL/MIT/Apache)', Icons.gavel_outlined),
    _EngineInfo('SAST · Dart Analyzer', '29+ AST-based static analysis rules', Icons.code),
    _EngineInfo('SAST · Semgrep', 'External pattern-based scanner', Icons.pattern_outlined),
    _EngineInfo('MAST · Manifest', 'AndroidManifest.xml & Info.plist audit', Icons.android),
    _EngineInfo('MAST · Permission CrossRef', 'Cross-reference permissions with usage', Icons.admin_panel_settings_outlined),
    _EngineInfo('MAST · Apktool', 'Binary APK/AAB inspection', Icons.extension),
    _EngineInfo('MAST · MobSF', 'Full mobile static analysis', Icons.security),
    _EngineInfo('RASP · Audit', 'Runtime protection & screen privacy rules', Icons.shield_outlined),
    _EngineInfo('DAST · Network', 'Server-side TLS & transport security probe', Icons.cloud_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _progressCtrl = AnimationController(
      vsync: this,
      duration: _loadingDuration,
    )..addListener(() {
        final idx = (_progressCtrl.value * _engineDisplay.length).floor();
        if (idx != _currentEngineIndex && idx <= _engineDisplay.length) {
          setState(() => _currentEngineIndex = idx.clamp(0, _engineDisplay.length - 1));
        }
      });

    _shieldCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _start();
  }

  Future<void> _start() async {
    // Auto-advance to home after 15s.
    Future.delayed(_loadingDuration, () {
      if (mounted && !_timedOut) {
        context.go('/');
      }
    });

    // Hard timeout: force navigation at 25s regardless.
    Future.delayed(_hardTimeout, () {
      if (mounted) {
        _timedOut = true;
        context.go('/');
      }
    });

    _progressCtrl.forward();
  }

  @override
  void dispose() {
    _progressCtrl.dispose();
    _shieldCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MacosContentBg.of(context),
      body: Stack(
        children: [
          // Background gradient (very subtle)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: Theme.of(context).brightness == Brightness.dark
                      ? [
                          const Color(0xFF1C1C1E),
                          const Color(0xFF242426),
                        ]
                      : [
                          const Color(0xFFF5F5F7),
                          const Color(0xFFECECEC),
                        ],
                ),
              ),
            ),
          ),

          // Window drag area (so user can move window during splash)
          Positioned.fill(
            child: GestureDetector(
              onPanUpdate: (_) {},
              behavior: HitTestBehavior.translucent,
            ),
          ),

          // Content
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _header(),
                    const SizedBox(height: 48),
                    _progressSection(),
                    const SizedBox(height: 32),
                    _engineList(),
                    const SizedBox(height: 40),
                    _projectInfo(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        AnimatedBuilder(
          animation: _shieldCtrl,
          builder: (context, child) {
            return Transform.scale(
              scale: 1.0 + (_shieldCtrl.value * 0.08),
              child: child,
            );
          },
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: MacosTokens.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(MacosTokens.radiusLg),
              boxShadow: [
                BoxShadow(
                  color: MacosTokens.accent.withValues(alpha: 0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.shield_outlined,
              size: 32,
              color: MacosTokens.accent,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Secureapps',
              style: SecureappsTypography.headingXl(
                  color: MacosText.primary(context)),
            ),
            const SizedBox(height: 4),
            Text(
              'AI-powered security scanner for Flutter',
              style: SecureappsTypography.bodyMd(
                  color: MacosText.secondary(context)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _progressSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Loading engines…',
              style: SecureappsTypography.headingSm(
                  color: MacosText.primary(context)),
            ),
            const Spacer(),
            Text(
              '${(_progressCtrl.value * 100).round()}%',
              style: SecureappsTypography.codeMd(
                  color: MacosTokens.accent),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(MacosTokens.radiusFull),
          child: AnimatedBuilder(
            animation: _progressCtrl,
            builder: (context, _) {
              return LinearProgressIndicator(
                value: _progressCtrl.value,
                minHeight: 4,
                backgroundColor:
                    MacosContentBg.surfaceAlt(context),
                valueColor:
                    const AlwaysStoppedAnimation(MacosTokens.accent),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _engineList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SCAN ENGINES',
          style: SecureappsTypography.labelSm(
              color: MacosText.tertiary(context)),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(_engineDisplay.length, (i) {
            final e = _engineDisplay[i];
            final done = i < _currentEngineIndex;
            final active = i == _currentEngineIndex;
            return _EngineChip(
              engine: e,
              done: done,
              active: active,
            );
          }),
        ),
      ],
    );
  }

  Widget _projectInfo() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: MacosContentBg.surface(context),
        borderRadius: BorderRadius.circular(MacosTokens.radiusLg),
        boxShadow: MacosTokens.cardShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline,
                  size: 16, color: MacosText.secondary(context)),
              const SizedBox(width: 8),
              Text(
                'Project Info',
                style: SecureappsTypography.headingSm(
                    color: MacosText.primary(context)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _infoRow('Version', '0.1.0+1'),
          _infoRow('Engines', '${_engineDisplay.length} scanners'),
          _infoRow('Coverage', 'SAST · SCA · MAST · RASP · DAST'),
          _infoRow('Platforms', 'Android · iOS · Desktop'),
          const SizedBox(height: 12),
          Text(
            'Secureapps inspects Flutter projects for security vulnerabilities, license issues, and code quality problems. Results are categorized by domain (Security, License, Quality, Runtime) so genuine security findings never get buried in noise.',
            style: SecureappsTypography.bodySm(
                color: MacosText.secondary(context)),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              key,
              style: SecureappsTypography.labelSm(
                  color: MacosText.tertiary(context)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: SecureappsTypography.bodySm(
                  color: MacosText.primary(context)),
            ),
          ),
        ],
      ),
    );
  }
}

class _EngineInfo {
  const _EngineInfo(this.name, this.description, this.icon);
  final String name;
  final String description;
  final IconData icon;
}

class _EngineChip extends StatelessWidget {
  const _EngineChip({
    required this.engine,
    required this.done,
    required this.active,
  });

  final _EngineInfo engine;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = done
        ? MacosTokens.low
        : active
            ? MacosTokens.accent
            : MacosText.tertiary(context);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: (active || done)
            ? color.withValues(alpha: 0.10)
            : MacosContentBg.surfaceAlt(context),
        borderRadius: BorderRadius.circular(MacosTokens.radiusMd),
        boxShadow: active
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (done)
            Icon(Icons.check_circle, size: 14, color: color)
          else if (active)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            )
          else
            Icon(engine.icon, size: 14, color: color),
          const SizedBox(width: 8),
          Text(
            engine.name,
            style: SecureappsTypography.labelSm(color: color),
          ),
        ],
      ),
    );
  }
}