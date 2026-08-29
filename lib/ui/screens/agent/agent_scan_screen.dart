import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../../agent/agent_pool.dart';
import '../../../core/di.dart';
import '../../../domain/models/scan_target.dart';
import '../../../domain/models/severity.dart';
import '../../../services/ai/ai_models.dart';
import '../../../services/ai/ai_provider.dart';
import '../../../services/ai/ai_service.dart';
import '../../state/agent_providers.dart';
import '../../theme/app_tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/app_title_bar.dart';
import '../home/device_picker_dialog.dart';

enum _TargetMode { file, folder, workspace, adb }

class _EscapeIntent extends Intent {
  const _EscapeIntent();
}

/// LLM-driven multi-agent scan: pick a target (file / folder / workspace /
/// live adb device), agents plan + run the installed CLIs, findings land in
/// the standard results flow.
class AgentScanScreen extends ConsumerStatefulWidget {
  const AgentScanScreen({super.key});

  @override
  ConsumerState<AgentScanScreen> createState() => _AgentScanScreenState();
}

class _AgentScanScreenState extends ConsumerState<AgentScanScreen> {
  _TargetMode _mode = _TargetMode.folder;
  ScanTarget? _target;
  String? _targetLabel;
  String? _error;
  bool _navigated = false;

  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    Future.microtask(() => ref.read(agentScanProvider.notifier).probeTools());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ── Target picking ──

  Future<void> _pickTarget() async {
    setState(() => _error = null);
    switch (_mode) {
      case _TargetMode.file:
        final result = await FilePicker.platform.pickFiles(
          dialogTitle: 'Select any file to scan',
        );
        final path = result?.files.single.path;
        if (path == null) return;
        _setTarget(
          FileTarget(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            created: DateTime.now(),
            absolutePath: path,
          ),
          path,
        );
      case _TargetMode.folder:
      case _TargetMode.workspace:
        final path = await FilePicker.platform.getDirectoryPath(
          dialogTitle: _mode == _TargetMode.folder
              ? 'Select Flutter project folder'
              : 'Select workspace folder',
        );
        if (path == null) return;
        if (_mode == _TargetMode.folder) {
          final spec = File(p.join(path, 'pubspec.yaml'));
          if (!await spec.exists()) {
            setState(
              () => _error =
                  'pubspec.yaml missing — use Workspace for non-Flutter projects.',
            );
            return;
          }
        }
        _setTarget(
          SourceDirTarget(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            created: DateTime.now(),
            absolutePath: path,
          ),
          path,
        );
      case _TargetMode.adb:
        final pick = await showDevicePickerDialog(context);
        if (pick == null) return;
        _setTarget(
          LiveDeviceTarget(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            created: DateTime.now(),
            adbSerial: pick.serial,
            packageName: pick.packageName,
          ),
          '${pick.serial} · ${pick.packageName}',
        );
    }
  }

  void _setTarget(ScanTarget target, String label) {
    setState(() {
      _target = target;
      _targetLabel = label;
    });
  }

  Future<void> _start() async {
    final target = _target;
    if (target == null) {
      setState(() => _error = 'Pick a target first.');
      return;
    }
    _navigated = false;
    setState(() => _error = null);
    await ref.read(agentScanProvider.notifier).start(target);
  }

  @override
  Widget build(BuildContext context) {
    final scan = ref.watch(agentScanProvider);
    final ai = getIt<AiService>();
    final activeConfig = ai.activeConfig;
    final readyProviders =
        ai.providers.values.where((pr) => pr.isConfigured).toList()
          ..sort((a, b) => a.type.index.compareTo(b.type.index));

    // Auto-navigate to results when the merged ScanResult lands.
    ref.listen(agentScanProvider, (_, next) {
      if (next.result != null && !_navigated && mounted) {
        _navigated = true;
        context.go('/results');
      }
    });

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): _EscapeIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _EscapeIntent: CallbackAction<_EscapeIntent>(
            onInvoke: (_) {
              ref.read(agentScanProvider.notifier).stop();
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
                  title: 'Agent Scan',
                  leading: Icon(
                    Icons.smart_toy_outlined,
                    size: 18,
                    color: AppColors.accent(context),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () {
                        ref.read(agentScanProvider.notifier).stop();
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
                        _TargetPickerRow(
                          mode: _mode,
                          onModeChanged: (m) => setState(() {
                            _mode = m;
                            _target = null;
                            _targetLabel = null;
                            _error = null;
                          }),
                          onPick: _pickTarget,
                          targetLabel: _targetLabel,
                        ),
                        const SizedBox(height: AppTokens.space3),
                        _ModelRow(
                          activeConfig: activeConfig,
                          readyProviders: readyProviders,
                          onSelected: (config) {
                            ai.setActiveProvider(config);
                            setState(() {});
                          },
                        ),
                        const SizedBox(height: AppTokens.space3),
                        _ToolPicker(
                          scan: scan,
                          onToggle: (name) => ref
                              .read(agentScanProvider.notifier)
                              .toggleTool(name),
                          onSelectAll: () => ref
                              .read(agentScanProvider.notifier)
                              .selectAllTools(),
                          onClear: () => ref
                              .read(agentScanProvider.notifier)
                              .clearToolSelection(),
                        ),
                        const SizedBox(height: AppTokens.space3),
                        _StartRow(
                          running: scan.running,
                          canStart: _target != null,
                          toolCount: scan.availableToolCount,
                          probing: scan.probing,
                          selectedCount: scan.selectedTools.length,
                          onStart: _start,
                          onStop: () =>
                              ref.read(agentScanProvider.notifier).stop(),
                        ),
                        if (scan.error != null || _error != null) ...[
                          const SizedBox(height: AppTokens.space2),
                          Text(
                            scan.error ?? _error!,
                            style: SecureappsTypography.bodySm(
                              color: AppColors.severity(
                                context,
                                Severity.critical,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppTokens.space4),
                        if (scan.lanes.isNotEmpty) ...[
                          SizedBox(
                            height: 108,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final lane in scan.lanes)
                                  _AgentLaneCard(lane: lane),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppTokens.space4),
                        ],
                        Expanded(
                          child: _LogConsole(
                            log: scan.log,
                            scrollController: _scrollController,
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

// ── Target picker ──

class _TargetPickerRow extends StatelessWidget {
  const _TargetPickerRow({
    required this.mode,
    required this.onModeChanged,
    required this.onPick,
    this.targetLabel,
  });

  final _TargetMode mode;
  final ValueChanged<_TargetMode> onModeChanged;
  final VoidCallback onPick;
  final String? targetLabel;

  static const _labels = {
    _TargetMode.file: ('File', Icons.description_outlined),
    _TargetMode.folder: ('Folder', Icons.folder_outlined),
    _TargetMode.workspace: ('Workspace', Icons.workspaces_outline),
    _TargetMode.adb: ('ADB Device', Icons.usb_outlined),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTokens.space3),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final m in _TargetMode.values) ...[
                _ModeChip(
                  label: _labels[m]!.$1,
                  icon: _labels[m]!.$2,
                  selected: mode == m,
                  onTap: () => onModeChanged(m),
                ),
                const SizedBox(width: AppTokens.space2),
              ],
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: onPick,
                icon: const Icon(Icons.folder_open, size: 16),
                label: Text(
                  mode == _TargetMode.adb ? 'Pick Device' : 'Pick Target',
                ),
              ),
            ],
          ),
          if (targetLabel != null) ...[
            const SizedBox(height: AppTokens.space2),
            Text(
              targetLabel!,
              style: SecureappsTypography.codeSm(
                color: AppColors.textSecondary(context),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space3,
          vertical: AppTokens.space1,
        ),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: Border.all(
            color: selected
                ? accent.withValues(alpha: 0.35)
                : AppColors.hairline(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? accent : AppColors.textSecondary(context),
            ),
            const SizedBox(width: AppTokens.space1),
            Text(
              label,
              style: SecureappsTypography.labelSm(
                color: selected ? accent : AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Model row ──

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.activeConfig,
    required this.readyProviders,
    required this.onSelected,
  });

  final AiProviderConfig? activeConfig;
  final List<AiProvider> readyProviders;
  final ValueChanged<AiProviderConfig> onSelected;

  @override
  Widget build(BuildContext context) {
    if (readyProviders.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppTokens.space3),
        decoration: BoxDecoration(
          color: AppColors.severitySurface(context, Severity.medium),
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(
            color: AppColors.severityBorder(context, Severity.medium),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.info_outline,
              size: 16,
              color: AppColors.severity(context, Severity.medium),
            ),
            const SizedBox(width: AppTokens.space2),
            Expanded(
              child: Text(
                'No AI provider configured. Add Ollama (local, no key) in '
                'Settings → AI Providers, then return here.',
                style: SecureappsTypography.bodySm(
                  color: AppColors.textSecondary(context),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space3,
        vertical: AppTokens.space2,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.psychology_outlined,
            size: 16,
            color: AppColors.textTertiary(context),
          ),
          const SizedBox(width: AppTokens.space2),
          Text(
            'MODEL',
            style: SecureappsTypography.labelSm(
              color: AppColors.textTertiary(context),
            ),
          ),
          const SizedBox(width: AppTokens.space3),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<AiProviderConfig>(
                // Guard: a stale/unconfigured active config would assert.
                value: readyProviders.any((pr) => pr.config == activeConfig)
                    ? activeConfig
                    : readyProviders.first.config,
                isDense: true,
                isExpanded: true,
                dropdownColor: AppColors.elevated(context),
                items: [
                  for (final provider in readyProviders)
                    DropdownMenuItem(
                      value: provider.config,
                      child: Text(
                        '${provider.type.displayName} · '
                        '${provider.config.model ?? provider.type.defaultModels.first}',
                        style: SecureappsTypography.codeSm(
                          color: AppColors.textPrimary(context),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (c) {
                  if (c != null) onSelected(c);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Tool picker ──

/// Per-run CLI whitelist: agent may only use checked tools. Unavailable
/// tools show struck-through and cannot be checked.
class _ToolPicker extends StatelessWidget {
  const _ToolPicker({
    required this.scan,
    required this.onToggle,
    required this.onSelectAll,
    required this.onClear,
  });

  final AgentUiState scan;
  final ValueChanged<String> onToggle;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    if (scan.probing) {
      return const SizedBox.shrink();
    }
    if (scan.tools.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(AppTokens.space3),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.terminal,
                size: 14,
                color: AppColors.textTertiary(context),
              ),
              const SizedBox(width: AppTokens.space2),
              Text(
                'AGENT TOOLS',
                style: SecureappsTypography.labelSm(
                  color: AppColors.textTertiary(context),
                ),
              ),
              const Spacer(),
              Text(
                '${scan.selectedTools.length} of '
                '${scan.availableToolCount} selected',
                style: SecureappsTypography.labelSm(
                  color: AppColors.textSecondary(context),
                ),
              ),
              const SizedBox(width: AppTokens.space3),
              TextButton(
                onPressed: scan.running ? null : onSelectAll,
                child: const Text('All'),
              ),
              TextButton(
                onPressed: scan.running ? null : onClear,
                child: const Text('None'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space2),
          Wrap(
            spacing: AppTokens.space2,
            runSpacing: AppTokens.space2,
            children: [
              for (final tool in scan.tools)
                _ToolChip(
                  name: tool.name,
                  available: tool.available,
                  selected: scan.selectedTools.contains(tool.name),
                  enabled: !scan.running,
                  onTap: () => onToggle(tool.name),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  const _ToolChip({
    required this.name,
    required this.available,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String name;
  final bool available;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(context);
    final missing = AppColors.textTertiary(context);
    final active = available && selected;

    return InkWell(
      onTap: enabled && available ? onTap : null,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space2,
          vertical: AppTokens.space1,
        ),
        decoration: BoxDecoration(
          color: active ? accent.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: AppTokens.severityBorderAlpha)
                : AppColors.hairline(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_box : Icons.check_box_outline_blank,
              size: 13,
              color: available
                  ? (selected ? accent : AppColors.textSecondary(context))
                  : missing,
            ),
            const SizedBox(width: AppTokens.space1),
            Text(
              available ? name : '$name (missing)',
              style: SecureappsTypography.codeSm(
                color: available
                    ? (selected
                          ? AppColors.textPrimary(context)
                          : AppColors.textSecondary(context))
                    : missing,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Start row ──

class _StartRow extends StatelessWidget {
  const _StartRow({
    required this.running,
    required this.canStart,
    required this.toolCount,
    required this.probing,
    required this.selectedCount,
    required this.onStart,
    required this.onStop,
  });

  final bool running;
  final bool canStart;
  final int toolCount;
  final bool probing;
  final int selectedCount;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        FilledButton.icon(
          onPressed: running || !canStart ? null : onStart,
          icon: const Icon(Icons.play_arrow, size: 18),
          label: const Text('Start Agent Scan'),
        ),
        const SizedBox(width: AppTokens.space2),
        OutlinedButton.icon(
          onPressed: running ? onStop : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.severity(context, Severity.critical),
          ),
          icon: const Icon(Icons.stop, size: 18),
          label: const Text('Stop'),
        ),
        const Spacer(),
        if (probing)
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else ...[
          Icon(
            Icons.terminal,
            size: 14,
            color: AppColors.textTertiary(context),
          ),
          const SizedBox(width: AppTokens.space2),
          Text(
            '$selectedCount/$toolCount tools selected',
            style: SecureappsTypography.bodySm(
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Agent lanes ──

class _AgentLaneCard extends StatelessWidget {
  const _AgentLaneCard({required this.lane});

  final AgentLaneState lane;

  @override
  Widget build(BuildContext context) {
    final (statusColor, statusLabel) = switch (lane.status) {
      AgentLaneStatus.planning => (AppColors.accent(context), 'PLANNING'),
      AgentLaneStatus.runningTool => (
        AppColors.severity(context, Severity.medium),
        'RUNNING',
      ),
      AgentLaneStatus.done => (
        AppColors.severity(context, Severity.low),
        'DONE',
      ),
      AgentLaneStatus.failed => (
        AppColors.severity(context, Severity.critical),
        'FAILED',
      ),
    };

    return Container(
      width: 220,
      margin: const EdgeInsets.only(right: AppTokens.space3),
      padding: const EdgeInsets.all(AppTokens.space3),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _StatusDot(
                color: statusColor,
                pulse: lane.status == AgentLaneStatus.planning,
              ),
              const SizedBox(width: AppTokens.space2),
              Text(
                lane.focus,
                style: SecureappsTypography.headingSm(
                  color: AppColors.textPrimary(context),
                ),
              ),
              const Spacer(),
              Text(
                statusLabel,
                style: SecureappsTypography.labelSm(color: statusColor),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space2),
          Text(
            lane.currentTool != null
                ? '→ ${lane.currentTool}'
                : (lane.summary ?? lane.error ?? '…'),
            style: SecureappsTypography.codeSm(
              color: lane.error != null
                  ? AppColors.severity(context, Severity.critical)
                  : AppColors.textSecondary(context),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const Spacer(),
          Text(
            'turns ${lane.turns} · findings ${lane.findings}',
            style: SecureappsTypography.labelSm(
              color: AppColors.textTertiary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color, this.pulse = false});

  final Color color;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    if (!pulse) {
      return Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );
    }
    return _PulsingDot(color: color);
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot({required this.color});

  final Color color;

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1.0).animate(_controller),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
      ),
    );
  }
}

// ── Console ──

/// Terminal-style merged agent log (same visual language as the scan
/// progress console).
class _LogConsole extends StatelessWidget {
  const _LogConsole({required this.log, required this.scrollController});

  final List<String> log;
  final ScrollController scrollController;

  Severity _levelSeverity(String line) {
    final l = line.toUpperCase();
    if (l.contains('FAILED') || l.contains('ERROR') || l.contains('REJECT')) {
      return Severity.critical;
    }
    if (l.contains('FINDINGS')) return Severity.medium;
    if (l.contains('FINISHED') || l.contains('END')) return Severity.low;
    return Severity.info;
  }

  @override
  Widget build(BuildContext context) {
    // Keep pinned to the tail as lines arrive.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
      }
    });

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
                  'AGENT ACTIVITY',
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
                child: log.isEmpty
                    ? Text(
                        'No activity yet — pick a target and start the scan.',
                        style: SecureappsTypography.codeSm(
                          color: AppColors.textTertiary(context),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: log.length,
                        itemBuilder: (_, i) {
                          final line = log[i];
                          final level = _levelSeverity(line);
                          final color = level == Severity.info
                              ? AppColors.textSecondary(context)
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
