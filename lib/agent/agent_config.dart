import 'dart:convert';

import 'package:hive_ce/hive.dart';

/// Persisted agent settings (Hive box 'agent_config_v1').
class AgentConfig {
  AgentConfig({
    this.maxAgents = 4,
    this.maxTurns = 25,
    this.enabledCategories = defaultCategories,
  });

  int maxAgents;
  int maxTurns;
  List<String> enabledCategories;

  static const defaultCategories = ['sast', 'sca', 'host', 'network'];

  Map<String, dynamic> toJson() => {
    'maxAgents': maxAgents,
    'maxTurns': maxTurns,
    'enabledCategories': enabledCategories,
  };

  static AgentConfig fromJson(Map<String, dynamic> json) => AgentConfig(
    maxAgents: (json['maxAgents'] as num?)?.toInt() ?? 4,
    maxTurns: (json['maxTurns'] as num?)?.toInt() ?? 25,
    enabledCategories:
        (json['enabledCategories'] as List?)?.map((c) => '$c').toList() ??
        defaultCategories,
  );
}

/// Loads/saves [AgentConfig] in Hive. Falls back to defaults when the box
/// is unavailable (e.g. locked by another process).
class AgentConfigStore {
  static const boxName = 'agent_config_v1';

  Future<AgentConfig> load() async {
    try {
      final box = await Hive.openBox<String>(boxName);
      final raw = box.get('config');
      if (raw == null) return AgentConfig();
      return AgentConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return AgentConfig();
    }
  }

  Future<void> save(AgentConfig config) async {
    try {
      final box = await Hive.openBox<String>(boxName);
      await box.put('config', jsonEncode(config.toJson()));
    } catch (_) {
      // Persistence is best-effort.
    }
  }
}
