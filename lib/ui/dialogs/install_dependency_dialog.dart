import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/models/scanner_capability.dart';

class InstallDependencyDialog extends StatefulWidget {
  const InstallDependencyDialog({
    super.key,
    required this.instructions,
    required this.scannerName,
  });
  final InstallInstructions instructions;
  final String scannerName;

  @override
  State<InstallDependencyDialog> createState() => _InstallDependencyDialogState();
}

class _InstallDependencyDialogState extends State<InstallDependencyDialog> {
  bool _installing = false;
  bool _installSuccess = false;
  final List<String> _installLog = [];
  bool _isDocker = false;

  late final ScrollController _contentScrollController;
  late final ScrollController _logScrollController;

  @override
  void initState() {
    super.initState();
    _contentScrollController = ScrollController();
    _logScrollController = ScrollController();
    _isDocker = widget.instructions.installCommands.any(
      (cmd) => cmd.contains('docker'),
    );
  }

  @override
  void dispose() {
    _contentScrollController.dispose();
    _logScrollController.dispose();
    super.dispose();
  }

  void _scrollToLogBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_logScrollController.hasClients) {
        _logScrollController.animateTo(
          _logScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _runInstall() async {
    setState(() {
      _installing = true;
      _installSuccess = false;
      _installLog.clear();
    });

    for (final cmd in widget.instructions.installCommands) {
      _installLog.add('> $cmd');
      _scrollToLogBottom();
      setState(() {});

      try {
        final parts = cmd.split(' ');
        final result = await Process.run(
          parts.first,
          parts.skip(1).toList(),
          runInShell: true,
        );
        final stdout = result.stdout.toString().trim();
        final stderr = result.stderr.toString().trim();
        if (stdout.isNotEmpty) _installLog.add(stdout);
        if (stderr.isNotEmpty) _installLog.add('STDERR: $stderr');
        _scrollToLogBottom();
        if (result.exitCode == 0) {
          if (_isDocker && cmd.contains('run')) {
            _installLog.add('⏳ Waiting for container to start...');
            _scrollToLogBottom();
            setState(() {});
            await Future.delayed(const Duration(seconds: 5));
            _installLog.add('✅ Container started! API key will be auto-detected on next scan.');
            _scrollToLogBottom();
          } else {
            _installLog.add('✅ Installation successful!');
            _scrollToLogBottom();
          }
          _installSuccess = true;
          setState(() {});
          return;
        } else {
          _installLog.add('❌ Exit code: ${result.exitCode}');
          _scrollToLogBottom();
        }
      } catch (e) {
        _installLog.add('❌ Failed: $e');
        _scrollToLogBottom();
      }
      setState(() {});
    }
  }

  Future<void> _copyCommand(String cmd) async {
    await Clipboard.setData(ClipboardData(text: cmd));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Command copied to clipboard'), duration: Duration(seconds: 1)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      icon: Icon(_isDocker ? Icons.memory : Icons.construction, color: cs.primary, size: 48),
      title: Text(_isDocker ? 'Start ${widget.instructions.toolName}' : 'Install ${widget.instructions.toolName}'),
      content: SizedBox(
        width: 500,
        child: Scrollbar(
          controller: _contentScrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _contentScrollController,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.instructions.description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Text('Install commands:', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                ...widget.instructions.installCommands.map((cmd) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: InkWell(
                    onTap: () => _copyCommand(cmd),
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              cmd,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Icon(Icons.copy, size: 16, color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                )),
                const SizedBox(height: 8),
                Text(
                  _isDocker
                      ? 'Click a command to copy. The "Start" button will run the container automatically.'
                      : 'Click a command to copy it. Run in PowerShell or CMD.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_installing || _installLog.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 200),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Scrollbar(
                      controller: _logScrollController,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _logScrollController,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: _installLog.map((line) => Text(
                            line,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              color: line.startsWith('❌') ? cs.error : line.startsWith('✅') ? Colors.green : null,
                            ),
                          )).toList(),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (widget.instructions.docsUrl != null)
          TextButton.icon(
            onPressed: () async {
              final uri = Uri.parse(widget.instructions.docsUrl!);
              if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.open_in_new),
            label: const Text('Docs'),
          ),
        if (_installSuccess)
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.check),
            label: const Text('Done — retry scan'),
          )
        else
          FilledButton.icon(
            onPressed: _installing ? null : _runInstall,
            icon: _installing
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(_isDocker ? Icons.play_circle : Icons.download),
            label: Text(_installing
                ? (_isDocker ? 'Starting container...' : 'Installing...')
                : (_isDocker ? 'Start Docker container' : 'Auto-install')),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_installSuccess),
          child: Text(_installSuccess ? 'Close' : 'Skip for now'),
        ),
      ],
    );
  }
}
