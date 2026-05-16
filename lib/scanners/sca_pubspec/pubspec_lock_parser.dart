import 'dart:io';

import 'package:yaml/yaml.dart';

class LockedPackage {
  const LockedPackage({
    required this.name,
    required this.version,
    required this.source,
    required this.dependency,
  });
  final String name;
  final String version;
  final String source;
  final String dependency;

  bool get isHosted => source == 'hosted';
}

class PubspecLockParser {
  static Future<List<LockedPackage>> parseFile(String path) async {
    final f = File(path);
    if (!await f.exists()) {
      throw FileSystemException('pubspec.lock not found', path);
    }
    final content = await f.readAsString();
    return parseString(content);
  }

  static List<LockedPackage> parseString(String yamlContent) {
    final doc = loadYaml(yamlContent);
    if (doc is! YamlMap) {
      throw const FormatException('pubspec.lock root must be a YAML map');
    }
    final packages = doc['packages'];
    if (packages is! YamlMap) return const [];
    final out = <LockedPackage>[];
    for (final entry in packages.entries) {
      final name = entry.key.toString();
      final spec = entry.value;
      if (spec is! YamlMap) continue;
      final source = spec['source']?.toString() ?? 'unknown';
      final dep = spec['dependency']?.toString() ?? 'unknown';
      final version = spec['version']?.toString() ?? '0.0.0';
      out.add(LockedPackage(
        name: name,
        version: version,
        source: source,
        dependency: dep,
      ));
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }
}
