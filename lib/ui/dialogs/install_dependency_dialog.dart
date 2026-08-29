import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/models/scanner_capability.dart';
import '../../domain/models/severity.dart';
import '../theme/app_tokens.dart';
import '../theme/typography.dart';
import '../widgets/app_dialog.dart';

class InstallDependencyDialog extends StatefulWidget {
  const InstallDependencyDialog({
    super.key,
    required this.instructions,
    required this.scannerName,
  });
  final InstallInstructions instructions;
  final String scannerName;

  @override
  State<InstallDependencyDialog> createState() =>
      _InstallDependencyDialogState();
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
            _installLog.add(
              '✅ Container started! API key will be auto-detected on next scan.',
            );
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
        const SnackBar(
          content: Text('Command copied to clipboard'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: _isDocker
          ? 'Start ${widget.instructions.toolName}'
          : 'Install ${widget.instructions.toolName}',
      icon: _isDocker ? Icons.memory : Icons.construction,
      width: 500,
      actions: [
        if (widget.instructions.docsUrl != null)
          TextButton.icon(
            onPressed: () async {
              final uri = Uri.parse(widget.instructions.docsUrl!);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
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
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_isDocker ? Icons.play_circle : Icons.download),
            label: Text(
              _installing
                  ? (_isDocker ? 'Starting container...' : 'Installing...')
                  : (_isDocker ? 'Start Docker container' : 'Auto-install'),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_installSuccess),
          child: Text(_installSuccess ? 'Close' : 'Skip for now'),
        ),
      ],
      child: SizedBox(
        width: 500,
        child: Scrollbar(
          controller: _contentScrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _contentScrollController,
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.space4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.instructions.description,
                    style: SecureappsTypography.bodyMd(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    'Install commands:',
                    style: SecureappsTypography.labelMd(
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space2),
                  ...widget.instructions.installCommands.map(
                    (cmd) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space1),
                      child: InkWell(
                        onTap: () => _copyCommand(cmd),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        child: Container(
                          padding: const EdgeInsets.all(AppTokens.space2),
                          decoration: BoxDecoration(
                            color: AppColors.codeBg(context),
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm,
                            ),
                            border: Border.all(
                              color: AppColors.hairline(context),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  cmd,
                                  style: SecureappsTypography.codeSm(
                                    color: AppColors.codeText(context),
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.copy,
                                size: 16,
                                color: AppColors.textTertiary(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space2),
                  Text(
                    _isDocker
                        ? 'Click a command to copy. The "Start" button will run the container automatically.'
                        : 'Click a command to copy it. Run in PowerShell or CMD.',
                    style: SecureappsTypography.bodySm(
                      color: AppColors.textTertiary(context),
                    ),
                  ),
                  if (_installing || _installLog.isNotEmpty) ...[
                    const SizedBox(height: AppTokens.space4),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 200),
                      padding: const EdgeInsets.all(AppTokens.space2),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt(context),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(color: AppColors.hairline(context)),
                      ),
                      child: Scrollbar(
                        controller: _logScrollController,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _logScrollController,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: _installLog
                                .map(
                                  (line) => Text(
                                    line,
                                    style: SecureappsTypography.codeSm(
                                      color: line.startsWith('❌')
                                          ? AppColors.severity(
                                              context,
                                              Severity.critical,
                                            )
                                          : line.startsWith('✅')
                                          ? AppColors.success(context)
                                          : AppColors.textSecondary(context),
                                    ),
                                  ),
                                )
                                .toList(),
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
      ),
    );
  }
}
