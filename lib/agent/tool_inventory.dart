import '../plugins/plugin_registry.dart';
import '../scanners/base/subprocess_runner.dart';
import 'builtin_tools.dart';

class ToolInfo {
  const ToolInfo({
    required this.name,
    required this.available,
    required this.source,
    this.version,
    this.description,
    this.defaultArgs = const [],
    this.category = 'general',
  });

  final String name;
  final bool available;

  /// 'builtin' or the plugin manifest name that contributed this tool.
  final String source;
  final String? version;
  final String? description;
  final List<String> defaultArgs;
  final String category;
}

/// Probes the machine for CLI tools usable by the agent: built-ins plus
/// everything declared by installed plugin manifests (required_binaries +
/// agent_tools entries).
class ToolInventory {
  ToolInventory(this._runner, {List<PluginManifest> plugins = const []}) {
    final seen = <String>{};
    for (final t in builtinTools) {
      if (seen.add(t.binary)) {
        _tools.add(
          ToolInfo(
            name: t.binary,
            available: false,
            source: 'builtin',
            description: t.description,
            defaultArgs: t.defaultArgs,
            category: t.category,
          ),
        );
      }
    }
    for (final plugin in plugins) {
      for (final bin in plugin.requiredBinaries) {
        if (seen.add(bin)) {
          _tools.add(
            ToolInfo(name: bin, available: false, source: plugin.name),
          );
        }
      }
      for (final t in plugin.agentTools) {
        if (seen.add(t.name)) {
          _tools.add(
            ToolInfo(
              name: t.command,
              available: false,
              source: plugin.name,
              description: t.description,
              defaultArgs: t.args,
              category: t.category,
            ),
          );
        } else {
          // Plugin contributes richer metadata for an already-known tool.
          final existing = _tools.firstWhere((x) => x.name == t.command);
          _tools[_tools.indexOf(existing)] = ToolInfo(
            name: existing.name,
            available: existing.available,
            source: existing.source,
            version: existing.version,
            description: t.description,
            defaultArgs: t.args,
            category: t.category,
          );
        }
      }
    }
  }

  final SubprocessRunner _runner;
  final List<ToolInfo> _tools = [];

  List<ToolInfo> get tools => List.unmodifiable(_tools);
  List<ToolInfo> get availableTools =>
      List.unmodifiable(_tools.where((t) => t.available));

  /// New inventory restricted to [names] (per-run whitelist subset).
  /// Probed availability is preserved.
  ToolInventory restrictTo(Set<String> names) {
    final inv = ToolInventory(_runner);
    inv._tools.addAll(_tools.where((t) => names.contains(t.name)));
    return inv;
  }

  /// Probe availability (+ best-effort version) for every known tool.
  Future<void> probe() async {
    await Future.wait(
      _tools.map((t) async {
        final ok = await _runner.isAvailable(t.name);
        String? version;
        if (ok) {
          final res = await _runner.run(t.name, [
            '--version',
          ], timeout: const Duration(seconds: 3));
          if (res.ok) {
            final lines = res.stdout
                .split('\n')
                .map((l) => l.trim())
                .where((l) => l.isNotEmpty);
            if (lines.isNotEmpty) version = lines.first;
          }
        }
        final i = _tools.indexOf(t);
        _tools[i] = ToolInfo(
          name: t.name,
          available: ok,
          source: t.source,
          version: version,
          description: t.description,
          defaultArgs: t.defaultArgs,
          category: t.category,
        );
      }),
    );
  }

  /// Whitelist check used by the agent dispatcher.
  bool isWhitelisted(String binary) =>
      _tools.any((t) => t.available && t.name == binary);

  ToolInfo? byName(String binary) {
    for (final t in _tools) {
      if (t.name == binary) return t;
    }
    return null;
  }

  /// Compact inventory block for the agent system prompt.
  String describe() {
    final buf = StringBuffer('Available tools:\n');
    for (final t in _tools) {
      buf.writeln(
        '- ${t.name}${t.version != null ? ' ($t.version)' : ''}'
        '${t.description != null ? ': ${t.description}' : ''}',
      );
    }
    return buf.toString();
  }
}
