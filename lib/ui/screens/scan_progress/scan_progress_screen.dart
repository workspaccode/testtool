import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/scanner_capability.dart';
import '../../../domain/models/severity.dart';
import '../../../domain/ports/scanner.dart';
import '../../dialogs/install_dependency_dialog.dart';
import '../../state/scan_providers.dart';
import '../../theme/app_tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/app_title_bar.dart';

class EscapeIntent extends Intent {
  const EscapeIntent();
}

class ScanProgressScreen extends ConsumerStatefulWidget {
  const ScanProgressScreen({super.key});

  @override
  ConsumerState<ScanProgressScreen> createState() => _ScanProgressScreenState();
}

class _ScanProgressScreenState extends ConsumerState<ScanProgressScreen> {
  final Map<String, double> _progress = {};
  final Map<String, String> _phase = {};
  final List<String> _log = [];
  bool _navigated = false;
  final Set<String> _shownDialogs = {};

  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _showInstallDialog(
    InstallInstructions instructions,
    String scannerName,
  ) async {
    if (_shownDialogs.contains(scannerName)) return;
    _shownDialogs.add(scannerName);

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => InstallDependencyDialog(
        instructions: instructions,
        scannerName: scannerName,
      ),
    );

    if (result == true && mounted) {
      _log.add('[$scannerName] ✅ Dependency installed — re-running scan');
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final scan = ref.watch(scanRunnerProvider);

    ref.listen(progressStreamProvider, (_, next) {
      next.whenData((ev) {
        final n = ev.scannerName;
        switch (ev.event) {
          case ScanProgress(:final fraction, :final phase):
            _progress[n] = fraction;
            if (phase != null) _phase[n] = phase;
          case ScanLog(:final line):
            _log.add('[$n] $line');
            if (_log.length > 200) _log.removeAt(0);
          case ScannerUnavailable(:final message, :final installInstructions):
            _log.add('[$n] ⚠ $message');
            if (_log.length > 200) _log.removeAt(0);
            if (installInstructions != null && mounted) {
              _showInstallDialog(installInstructions, n);
            }
          case ScanFinding():
          case ScanCompleted():
          case ScanFailed():
            break;
        }
        if (mounted) {
          Future.microtask(() {
            if (mounted) {
              setState(() {});
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scrollController.hasClients) {
                  _scrollController.animateTo(
                    _scrollController.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOut,
                  );
                }
              });
            }
          });
        }
      });
    });

    ref.listen(scanRunnerProvider, (_, next) {
      next.whenData((result) {
        if (result != null && !_navigated && mounted) {
          _navigated = true;
          ref.read(latestResultProvider.notifier).state = result;
          context.go('/results');
        }
      });
    });

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.escape): const EscapeIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          EscapeIntent: CallbackAction<EscapeIntent>(
            onInvoke: (_) {
              ref.read(activeTargetProvider.notifier).state = null;
              context.go('/');
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: AppColors.window(context),
            body: Column(
              children: [
                AppTitleBar(
                  title: 'Scanning target…',
                  actions: [
                    TextButton(
                      onPressed: () {
                        ref.read(activeTargetProvider.notifier).state = null;
                        context.go('/');
                      },
                      child: Text(
                        'Cancel',
                        style: SecureappsTypography.labelSm(
                          color: AppColors.severity(context, Severity.critical),
                        ),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.space4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'SCANNERS',
                          style: SecureappsTypography.labelSm(
                            color: AppColors.textTertiary(context),
                          ),
                        ),
                        const SizedBox(height: AppTokens.space2),
                        ..._progress.entries.map(
                          (e) => _ScannerRow(
                            name: e.key,
                            fraction: e.value,
                            phase: _phase[e.key],
                          ),
                        ),
                        const SizedBox(height: AppTokens.space4),
                        Expanded(
                          child: _LogConsole(
                            log: _log,
                            scrollController: _scrollController,
                          ),
                        ),
                        if (scan.hasError)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: AppTokens.space2,
                            ),
                            child: Text(
                              'Error: ${scan.error}',
                              style: SecureappsTypography.bodySm(
                                color: AppColors.severity(
                                  context,
                                  Severity.critical,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScannerRow extends StatelessWidget {
  const _ScannerRow({required this.name, required this.fraction, this.phase});

  final String name;
  final double fraction;
  final String? phase;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final done = fraction >= 1.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.space1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                done ? Icons.check_circle : Icons.circle_outlined,
                size: 14,
                color: done
                    ? AppColors.severity(context, Severity.low)
                    : accent,
              ),
              const SizedBox(width: AppTokens.space2),
              Text(
                name,
                style: SecureappsTypography.codeSm(
                  color: AppColors.textPrimary(context),
                ),
              ),
              if (phase != null) ...[
                const SizedBox(width: AppTokens.space2),
                Expanded(
                  child: Text(
                    phase!,
                    style: SecureappsTypography.bodySm(
                      color: AppColors.textSecondary(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              const Spacer(),
              Text(
                '${(fraction * 100).toInt()}%',
                style: SecureappsTypography.codeSm(
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space1),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.radiusFull),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 3,
              backgroundColor: AppColors.surfaceAlt(context),
              valueColor: AlwaysStoppedAnimation(accent),
            ),
          ),
        ],
      ),
    );
  }
}

/// Terminal-style log console: inset well, mono lines, level-colored
/// prefixes, autoscroll handled by the parent.
class _LogConsole extends StatelessWidget {
  const _LogConsole({required this.log, required this.scrollController});

  final List<String> log;
  final ScrollController scrollController;

  Severity _levelSeverity(String line) {
    final l = line.toUpperCase();
    if (l.contains('ERROR') || l.contains('FAILED')) return Severity.critical;
    if (l.contains('⚠') || l.contains('WARN')) return Severity.high;
    if (l.contains('✅') || l.contains('DONE')) return Severity.low;
    return Severity.info;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space3,
              vertical: AppTokens.space2,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppTokens.radiusLg - 1),
              ),
              border: Border(
                bottom: BorderSide(color: AppColors.hairline(context)),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.terminal,
                  size: 14,
                  color: AppColors.textTertiary(context),
                ),
                const SizedBox(width: AppTokens.space2),
                Text(
                  'OUTPUT',
                  style: SecureappsTypography.labelSm(
                    color: AppColors.textTertiary(context),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.space2),
              child: Scrollbar(
                controller: scrollController,
                thumbVisibility: true,
                child: ListView.builder(
                  controller: scrollController,
                  reverse: false,
                  itemCount: log.length,
                  itemBuilder: (_, i) {
                    final line = log[i];
                    final level = _levelSeverity(line);
                    final color = level == Severity.info
                        ? (line.contains('[')
                              ? AppColors.textSecondary(context)
                              : AppColors.textPrimary(context))
                        : AppColors.severity(context, level);
                    return Text(
                      line,
                      style: SecureappsTypography.codeSm(color: color),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
