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
  });

  final String name;
  final String version;
  final String description;
  final List<PluginScannerDef> scanners;
  final List<PluginInspectorTabDef> inspectorTabs;
  final List<String> requiredBinaries;

  static PluginManifest? fromYaml(String yaml, String sourcePath) {
    try {
      final doc = loadYaml(yaml);
      if (doc is! YamlMap) return null;

      final scanners = <PluginScannerDef>[];
      final scannerList = doc['scanners'];
      if (scannerList is YamlList) {
        for (final s in scannerList) {
          if (s is YamlMap) {
            scanners.add(PluginScannerDef(
              name: s['name'] as String? ?? '',
              category: s['category'] as String? ?? 'custom',
              entryPoint: s['entry_point'] as String? ?? '',
            ));
          }
        }
      }

      final tabs = <PluginInspectorTabDef>[];
      final tabList = doc['inspector_tabs'];
      if (tabList is YamlList) {
        for (final t in tabList) {
          if (t is YamlMap) {
            tabs.add(PluginInspectorTabDef(
              label: t['label'] as String? ?? '',
              icon: t['icon'] as String? ?? 'extension',
              entryPoint: t['entry_point'] as String? ?? '',
            ));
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

      return PluginManifest(
        name: doc['name'] as String? ?? p.basenameWithoutExtension(sourcePath),
        version: doc['version'] as String? ?? '0.0.0',
        description: doc['description'] as String? ?? '',
        scanners: scanners,
        inspectorTabs: tabs,
        requiredBinaries: requiredBinaries,
      );
    } catch (_) {
      return null;
    }
  }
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

  Future<void> discoverPlugins(String pluginsDir) async {
    final dir = Directory(pluginsDir);
    if (!dir.existsSync()) return;

    final yamlFiles = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.yaml') || f.path.endsWith('.yml'))
        .toList();

    for (final file in yamlFiles) {
      try {
        final yaml = await file.readAsString();
        final manifest = PluginManifest.fromYaml(yaml, file.path);
        if (manifest != null) {
          _plugins.add(manifest);
        } else {
          _errors.add('Invalid manifest: ${file.path}');
        }
      } catch (e) {
        _errors.add('Failed to read ${file.path}: $e');
      }
    }
  }
}
