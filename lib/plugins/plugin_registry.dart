import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

class PluginManifest {
  const PluginManifest({
    required this.name,
    required this.version,
    required this.description,
    this.scanners = const [],
    this.inspectorTabs = const [],
    this.requiredBinaries = const [],
    this.agentTools = const [],
  });

  final String name;
  final String version;
  final String description;
  final List<PluginScannerDef> scanners;
  final List<PluginInspectorTabDef> inspectorTabs;
  final List<String> requiredBinaries;
  final List<PluginAgentToolDef> agentTools;

  static PluginManifest? fromYaml(String yaml, String sourcePath) {
    try {
      final doc = loadYaml(yaml);
      if (doc is! YamlMap) return null;

      final scanners = <PluginScannerDef>[];
      final scannerList = doc['scanners'];
      if (scannerList is YamlList) {
        for (final s in scannerList) {
          if (s is YamlMap) {
            scanners.add(
              PluginScannerDef(
                name: s['name'] as String? ?? '',
                category: s['category'] as String? ?? 'custom',
                entryPoint: s['entry_point'] as String? ?? '',
              ),
            );
          }
        }
      }

      final tabs = <PluginInspectorTabDef>[];
      final tabList = doc['inspector_tabs'];
      if (tabList is YamlList) {
        for (final t in tabList) {
          if (t is YamlMap) {
            tabs.add(
              PluginInspectorTabDef(
                label: t['label'] as String? ?? '',
                icon: t['icon'] as String? ?? 'extension',
                entryPoint: t['entry_point'] as String? ?? '',
              ),
            );
          }
        }
      }

      final requiredBinaries = <String>[];
      final bins = doc['required_binaries'];
      if (bins is YamlList) {
        for (final b in bins) {
          if (b is String) requiredBinaries.add(b);
        }
      }

      final agentTools = <PluginAgentToolDef>[];
      final toolList = doc['agent_tools'];
      if (toolList is YamlList) {
        for (final t in toolList) {
          if (t is YamlMap) {
            final args = <String>[];
            final rawArgs = t['args'];
            if (rawArgs is YamlList) {
              for (final a in rawArgs) {
                if (a is String) args.add(a);
              }
            }
            agentTools.add(
              PluginAgentToolDef(
                name: t['name'] as String? ?? '',
                description: t['description'] as String? ?? '',
                command: t['command'] as String? ?? '',
                args: args,
                category: t['category'] as String? ?? 'general',
              ),
            );
          }
        }
      }

      return PluginManifest(
        name: doc['name'] as String? ?? p.basenameWithoutExtension(sourcePath),
        version: doc['version'] as String? ?? '0.0.0',
        description: doc['description'] as String? ?? '',
        scanners: scanners,
        inspectorTabs: tabs,
        requiredBinaries: requiredBinaries,
        agentTools: agentTools,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Tool a plugin contributes to the agent's whitelist. `command` must be a
/// bare binary name (validated at dispatch); `{target}` / `{workDir}` in
/// [args] are substituted at dispatch time.
class PluginAgentToolDef {
  const PluginAgentToolDef({
    required this.name,
    required this.description,
    required this.command,
    this.args = const [],
    this.category = 'general',
  });
  final String name;
  final String description;
  final String command;
  final List<String> args;
  final String category;
}

class PluginScannerDef {
  const PluginScannerDef({
    required this.name,
    required this.category,
    required this.entryPoint,
  });
  final String name;
  final String category;
  final String entryPoint;
}

class PluginInspectorTabDef {
  const PluginInspectorTabDef({
    required this.label,
    required this.icon,
    required this.entryPoint,
  });
  final String label;
  final String icon;
  final String entryPoint;
}

class PluginRegistry {
  final List<PluginManifest> _plugins = [];
  final List<String> _errors = [];

  List<PluginManifest> get plugins => List.unmodifiable(_plugins);
  List<String> get errors => List.unmodifiable(_errors);

  /// Register a manifest discovered outside the plugins dir (e.g. freshly
  /// installed from GitHub). No-op if a plugin with the same name exists.
  void addManifest(PluginManifest manifest) {
    if (_plugins.any((p) => p.name == manifest.name)) return;
    _plugins.add(manifest);
  }

  void removeByName(String name) => _plugins.removeWhere((p) => p.name == name);

  Future<void> discoverPlugins(String pluginsDir) async {
    final dir = Directory(pluginsDir);
    if (!dir.existsSync()) return;

    // Loose manifests at the root plus one manifest per installed
    // (cloned/unzipped) repo subdirectory.
    final candidates = <File>[
      ...dir
          .listSync(followLinks: false)
          .whereType<File>()
          .where((f) => f.path.endsWith('.yaml') || f.path.endsWith('.yml')),
    ];
    for (final entry
        in dir.listSync(followLinks: false).whereType<Directory>()) {
      final manifest = _findManifestInRepo(entry);
      if (manifest != null) candidates.add(manifest);
    }

    for (final file in candidates) {
      try {
        final yaml = await file.readAsString();
        final manifest = PluginManifest.fromYaml(yaml, file.path);
        if (manifest != null) {
          addManifest(manifest);
        } else {
          _errors.add('Invalid manifest: ${file.path}');
        }
      } catch (e) {
        _errors.add('Failed to read ${file.path}: $e');
      }
    }
  }

  /// Finds `plugin.yaml`/`plugin.yml` inside a cloned repo dir, searching up
  /// to 3 levels deep and skipping VCS/build noise. Null when absent.
  File? _findManifestInRepo(Directory repo, {int depth = 0}) {
    const skip = ['.git', 'node_modules', 'build', '.dart_tool', 'dist'];
    if (depth > 3) return null;
    try {
      final entries = repo.listSync(followLinks: false);
      for (final f in entries.whereType<File>()) {
        final base = p.basename(f.path).toLowerCase();
        if (base == 'plugin.yaml' || base == 'plugin.yml') return f;
      }
      for (final d in entries.whereType<Directory>()) {
        if (skip.contains(p.basename(d.path))) continue;
        final found = _findManifestInRepo(d, depth: depth + 1);
        if (found != null) return found;
      }
    } catch (_) {
      // Unreadable dir — skip.
    }
    return null;
  }
}
