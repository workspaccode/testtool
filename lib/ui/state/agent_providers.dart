import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../agent/agent_config.dart';
import '../../agent/agent_pool.dart';
import '../../agent/tool_inventory.dart';
import '../../core/di.dart';
import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../plugins/plugin_registry.dart';
import '../../scanners/base/subprocess_runner.dart';
import '../../services/ai/ai_service.dart';
import 'scan_providers.dart';

/// Persisted agent settings (max agents, max turns, categories).
final agentConfigProvider =
    StateNotifierProvider<AgentConfigNotifier, AgentConfig>((ref) {
      return AgentConfigNotifier();
    });

class AgentConfigNotifier extends StateNotifier<AgentConfig> {
  AgentConfigNotifier() : super(AgentConfig()) {
    _load();
  }

  Future<void> _load() async {
    state = await AgentConfigStore().load();
  }

  Future<void> setMaxAgents(int value) async {
    state = AgentConfig()
      ..maxAgents = value
      ..maxTurns = state.maxTurns
      ..enabledCategories = state.enabledCategories;
    await _save();
  }

  Future<void> setMaxTurns(int value) async {
    state = AgentConfig()
      ..maxAgents = state.maxAgents
      ..maxTurns = value
      ..enabledCategories = state.enabledCategories;
    await _save();
  }

  Future<void> _save() => AgentConfigStore().save(state);
}

/// UI-facing snapshot of one agent run.
class AgentUiState {
  const AgentUiState({
    this.lanes = const [],
    this.log = const [],
    this.running = false,
    this.probing = false,
    this.tools = const [],
    this.selectedTools = const {},
    this.result,
    this.error,
  });

  final List<AgentLaneState> lanes;
  final List<String> log;
  final bool running;

  /// All probed tools (installed or not), for the picker.
  final bool probing;
  final List<ToolInfo> tools;

  /// Per-run whitelist. Defaults to every installed tool.
  final Set<String> selectedTools;
  final ScanResult? result;
  final String? error;

  int get availableToolCount => tools.where((t) => t.available).length;

  AgentUiState copyWith({
    List<AgentLaneState>? lanes,
    List<String>? log,
    bool? running,
    bool? probing,
    List<ToolInfo>? tools,
    Set<String>? selectedTools,
    ScanResult? result,
    String? error,
  }) => AgentUiState(
    lanes: lanes ?? this.lanes,
    log: log ?? this.log,
    running: running ?? this.running,
    probing: probing ?? this.probing,
    tools: tools ?? this.tools,
    selectedTools: selectedTools ?? this.selectedTools,
    result: result ?? this.result,
    error: error ?? this.error,
  );
}

/// Drives the agent pool for the /agent screen. Emits lane states + merged
/// log, and forwards the final ScanResult to [latestResultProvider] so the
/// results/inspector screens pick it up natively.
final agentScanProvider =
    StateNotifierProvider<AgentScanController, AgentUiState>((ref) {
      return AgentScanController(ref);
    });

class AgentScanController extends StateNotifier<AgentUiState> {
  AgentScanController(this._ref) : super(const AgentUiState());

  final Ref _ref;
  AgentPool? _pool;
  StreamSubscription<AgentRunState>? _stateSub;
  StreamSubscription<ScanResult>? _resultSub;

  static const _maxLogLines = 300;

  /// Probes CLI tools (without starting a run) so the screen can show what
  /// the agent will have available. Default selection = every installed tool.
  Future<void> probeTools() async {
    state = state.copyWith(probing: true);
    try {
      final inventory = _buildInventory();
      await inventory.probe();
      final tools = inventory.tools;
      state = state.copyWith(
        probing: false,
        tools: tools,
        selectedTools: tools
            .where((t) => t.available)
            .map((t) => t.name)
            .toSet(),
      );
    } catch (e) {
      state = state.copyWith(probing: false, error: '$e');
    }
  }

  /// Toggles one tool in the per-run whitelist.
  void toggleTool(String name) {
    if (state.running) return;
    final next = {...state.selectedTools};
    if (!next.remove(name)) next.add(name);
    state = state.copyWith(selectedTools: next);
  }

  void selectAllTools() {
    state = state.copyWith(
      selectedTools: state.tools
          .where((t) => t.available)
          .map((t) => t.name)
          .toSet(),
    );
  }

  void clearToolSelection() =>
      state = state.copyWith(selectedTools: <String>{});

  Future<void> start(ScanTarget target) async {
    if (state.running) return;
    final aiService = getIt<AiService>();
    if (aiService.activeProvider == null) {
      // Auto-select the first configured provider (usually Ollama).
      final ready = aiService.providers.values
          .where((p) => p.isConfigured)
          .toList();
      if (ready.isEmpty) {
        state = state.copyWith(
          error: 'No AI provider configured — add one in Settings → AI.',
        );
        return;
      }
      aiService.setActiveProvider(ready.first.config);
    }
    if (state.selectedTools.isEmpty) {
      state = state.copyWith(
        error: 'Select at least one CLI tool for the agents to use.',
      );
      return;
    }

    state = state.copyWith(
      lanes: const [],
      log: const [],
      result: null,
      error: null,
      running: true,
    );

    final full = _buildInventory();
    await full.probe();
    // Re-apply the user's selection against freshly probed availability.
    final selected = {
      for (final t in full.tools)
        if (state.selectedTools.contains(t.name) && t.available) t.name,
    };
    if (selected.isEmpty) {
      state = state.copyWith(
        running: false,
        error: 'Selected tools are no longer available — re-pick and retry.',
      );
      return;
    }
    final inventory = full.restrictTo(selected);

    final pool = AgentPool(
      aiService: aiService,
      inventory: inventory,
      config: _ref.read(agentConfigProvider),
    );
    _pool = pool;
    _stateSub = pool.stateStream.listen((s) {
      state = state.copyWith(
        lanes: s.lanes,
        running: s.running,
        log: s.log.length > _maxLogLines
            ? s.log.sublist(s.log.length - _maxLogLines)
            : s.log,
      );
    });
    _resultSub = pool.resultStream.listen((result) {
      _ref.read(latestResultProvider.notifier).state = result;
      state = state.copyWith(result: result, running: false);
    });

    try {
      await pool.run(target);
    } catch (e) {
      state = state.copyWith(running: false, error: '$e');
    }
  }

  void stop() {
    _pool?.stop();
    state = state.copyWith(running: false);
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _resultSub?.cancel();
    _pool?.dispose();
    super.dispose();
  }

  ToolInventory _buildInventory() {
    final runner = getIt<SubprocessRunner>();
    final plugins = getIt<PluginRegistry>();
    return ToolInventory(runner, plugins: plugins.plugins);
  }
}
