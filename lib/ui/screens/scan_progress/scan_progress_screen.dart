import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/scanner_capability.dart';
import '../../../domain/ports/scanner.dart';
import '../../dialogs/install_dependency_dialog.dart';
import '../../state/scan_providers.dart';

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

  Future<void> _showInstallDialog(InstallInstructions instructions, String scannerName) async {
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
            appBar: AppBar(
              title: const Text('Scanning target...'),
              actions: [
                TextButton(
                  onPressed: () {
                    ref.read(activeTargetProvider.notifier).state = null;
                    context.go('/');
                  },
                  child: const Text('Cancel', style: TextStyle(color: Colors.redAccent)),
                ),
              ],
            ),
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Scanners progress', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  ..._progress.entries.map((e) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                  Text(e.key, style: const TextStyle(fontWeight: FontWeight.w500)),
                                  const Spacer(),
                                  Text('${(e.value * 100).toInt()}%'),
                              ],
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(value: e.value),
                            if (_phase[e.key] != null)
                              Text(_phase[e.key]!, style: const TextStyle(fontSize: 11)),
                          ],
                        ),
                      )),
                  const SizedBox(height: 16),
                  Text('Log', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Scrollbar(
                        controller: _scrollController,
                        thumbVisibility: true,
                        child: ListView.builder(
                          controller: _scrollController,
                          reverse: false,
                          itemCount: _log.length,
                          itemBuilder: (_, i) => Text(
                            _log[i],
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (scan.hasError)
                    Text('Error: ${scan.error}',
                        style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
