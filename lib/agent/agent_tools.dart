import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/models/scan_target.dart';
import '../domain/models/severity.dart';
import '../domain/models/vulnerability.dart';
import '../scanners/base/subprocess_runner.dart';
import 'agent_protocol.dart';
import 'tool_inventory.dart';

/// Result of dispatching one [AgentAction].
class ToolExecution {
  const ToolExecution({
    required this.ok,
    required this.observation,
    this.findings = const [],
  });

  /// Whether the action executed (not whether the underlying tool exited 0).
  final bool ok;

  /// Text observation fed back to the model.
  final String observation;

  /// Validated findings from report_findings.
  final List<Vulnerability> findings;
}

/// Guarded action dispatcher. Every action is validated before execution:
/// whitelist-only binaries, path containment, size caps, turn caps.
class AgentToolDispatcher {
  AgentToolDispatcher({
    required this.inventory,
    required this.target,
    required this.workDir,
    required this.audit,
    SubprocessRunner? runner,
  }) : _runner = runner ?? SubprocessRunner();

  final ToolInventory inventory;
  final ScanTarget target;
  final String workDir;
  final void Function(String line) audit;
  final SubprocessRunner _runner;

  static const maxReadBytes = 200 * 1024;
  static const maxOutputChars = 20000;
  static const toolTimeout = Duration(minutes: 10);

  String get _targetRoot => switch (target) {
    SourceDirTarget t => p.canonicalize(t.absolutePath),
    ApkFileTarget t => p.canonicalize(p.dirname(t.absolutePath)),
    FileTarget t => p.canonicalize(p.dirname(t.absolutePath)),
    _ => p.canonicalize(workDir),
  };

  Future<ToolExecution> dispatch(AgentAction action) async {
    switch (action.type) {
      case 'run_tool':
        return _runTool(action);
      case 'read_file':
        return _readFile(action.path!);
      case 'list_dir':
        return _listDir(action.path!);
      case 'report_findings':
        return _reportFindings(action.findings!);
      default:
        audit('REJECT unknown action: ${action.type}');
        return ToolExecution(
          ok: false,
          observation: 'Error: unknown action "${action.type}".',
        );
    }
  }

  Future<ToolExecution> _runTool(AgentAction action) async {
    final tool = action.tool!;
    final info = inventory.byName(tool);
    if (info == null || !info.available) {
      audit('REJECT tool not whitelisted/available: $tool');
      return ToolExecution(
        ok: false,
        observation:
            'Error: tool "$tool" is not installed or not whitelisted. '
            'Use only tools from the inventory.',
      );
    }

    var args = List<String>.from(action.args ?? const []);
    if (args.isEmpty) args = List<String>.from(info.defaultArgs);
    args = _substitute(args);

    audit('RUN $tool ${args.join(' ')}');
    final res = await _runner.run(
      tool,
      args,
      workingDirectory: workDir,
      timeout: toolTimeout,
    );
    final out = _truncate('exit=${res.exitCode}\n${res.stdout}${res.stderr}');
    audit('DONE $tool exit=${res.exitCode}');

    return ToolExecution(ok: true, observation: out);
  }

  Future<ToolExecution> _readFile(String path) async {
    final resolved = _resolveInsideTarget(path);
    if (resolved == null) {
      audit('REJECT read_file outside target: $path');
      return ToolExecution(
        ok: false,
        observation: 'Error: path must stay inside the scan target.',
      );
    }
    final f = File(resolved);
    if (!await f.exists()) {
      return ToolExecution(
        ok: false,
        observation: 'Error: file not found: $path',
      );
    }
    final stat = await f.length();
    if (stat > maxReadBytes) {
      return ToolExecution(
        ok: false,
        observation:
            'Error: file too large (${stat ~/ 1024}KB, cap '
            '${maxReadBytes ~/ 1024}KB). Read it with a tool instead.',
      );
    }
    final bytes = await f.readAsBytes();
    if (bytes.contains(0)) {
      return ToolExecution(
        ok: false,
        observation: 'Error: binary file, not readable.',
      );
    }
    audit('READ ${p.relative(resolved, from: workDir)} (${stat}B)');
    return ToolExecution(
      ok: true,
      observation:
          '=== ${p.relative(resolved, from: workDir)} ===\n'
          '${_truncate(utf8ish(bytes))}',
    );
  }

  Future<ToolExecution> _listDir(String path) async {
    final resolved = _resolveInsideTarget(path);
    if (resolved == null) {
      audit('REJECT list_dir outside target: $path');
      return ToolExecution(
        ok: false,
        observation: 'Error: path must stay inside the scan target.',
      );
    }
    final dir = Directory(resolved);
    if (!await dir.exists()) {
      return ToolExecution(
        ok: false,
        observation: 'Error: directory not found: $path',
      );
    }
    final entries = <String>[];
    await for (final e in dir.list(followLinks: false)) {
      final name = p.basename(e.path);
      entries.add(e is Directory ? '$name/' : name);
      if (entries.length >= 500) {
        entries.add('... (truncated at 500 entries)');
        break;
      }
    }
    entries.sort();
    audit('LIST $path (${entries.length} entries)');
    return ToolExecution(
      ok: true,
      observation: '=== $path ===\n${entries.take(200).join('\n')}',
    );
  }

  ToolExecution _reportFindings(List<Map<String, dynamic>> raw) {
    final findings = <Vulnerability>[];
    final rejected = <String>[];
    for (var i = 0; i < raw.length; i++) {
      final v = _validateFinding(raw[i], i);
      if (v != null) {
        findings.add(v);
      } else {
        rejected.add('#$i');
      }
    }
    if (findings.isEmpty) {
      return ToolExecution(
        ok: false,
        observation:
            'Error: all findings rejected validation. Required fields: '
            'ruleId, title, severity (critical|high|medium|low|info), '
            'category (sca|sast|mast|dast|uiux|runtime|host), description. '
            'Rejected indices: ${rejected.join(', ')}',
      );
    }
    audit('FINDINGS ${findings.length} accepted, ${rejected.length} rejected');
    return ToolExecution(
      ok: true,
      findings: findings,
      observation:
          'Accepted ${findings.length} finding(s)${rejected.isNotEmpty ? ', rejected ${rejected.length} invalid' : ''}. Continue or finish.',
    );
  }

  Vulnerability? _validateFinding(Map<String, dynamic> f, int index) {
    final ruleId = f['ruleId'] as String?;
    final title = f['title'] as String?;
    final description = f['description'] as String?;
    if (ruleId == null || ruleId.isEmpty) return null;
    if (title == null || title.isEmpty) return null;
    if (description == null || description.isEmpty) return null;

    Severity severity;
    try {
      severity = Severity.values.firstWhere(
        (s) => s.name == (f['severity'] as String? ?? ''),
      );
    } catch (_) {
      return null;
    }
    ScanCategory category;
    try {
      category = ScanCategory.values.firstWhere(
        (c) => c.name == (f['category'] as String? ?? ''),
      );
    } catch (_) {
      return null;
    }

    Location? location;
    final rawLoc = f['location'];
    if (rawLoc is Map<String, dynamic>) {
      final filePath = rawLoc['filePath'] as String?;
      if (filePath != null && filePath.isNotEmpty) {
        location = Location(
          filePath: filePath,
          startLine: (rawLoc['startLine'] as num?)?.toInt(),
          endLine: (rawLoc['endLine'] as num?)?.toInt(),
        );
      }
    }

    final refs = f['references'];
    final now = DateTime.now();
    return Vulnerability(
      id: 'agent-$index-${now.microsecondsSinceEpoch}',
      ruleId: ruleId,
      severity: severity,
      category: category,
      scannerName: 'agent',
      title: title,
      description: description,
      detectedAt: now,
      remediation: f['remediation'] as String?,
      references: refs is List ? refs.map((r) => '$r').toList() : const [],
      location: location,
      cveId: f['cveId'] as String?,
      cweId: f['cweId'] as String?,
      cvssScore: (f['cvssScore'] as num?)?.toDouble(),
    );
  }

  // ── Guards ──

  List<String> _substitute(List<String> args) => args
      .map(
        (a) => a
            .replaceAll('{target}', switch (target) {
              SourceDirTarget t => t.absolutePath,
              ApkFileTarget t => t.absolutePath,
              FileTarget t => t.absolutePath,
              LiveDeviceTarget t => t.packageName,
              _ => workDir,
            })
            .replaceAll('{workDir}', workDir),
      )
      .toList();

  String? _resolveInsideTarget(String path) {
    final root = _targetRoot;
    final expanded = path.startsWith('.') || p.isRelative(path)
        ? p.join(workDir, path)
        : path;
    final resolved = p.canonicalize(expanded);
    if (resolved != root && !resolved.startsWith('$root${p.separator}')) {
      return null;
    }
    return resolved;
  }

  String _truncate(String s) =>
      s.length <= maxOutputChars ? s : s.substring(s.length - maxOutputChars);

  static String utf8ish(List<int> bytes) {
    try {
      return String.fromCharCodes(bytes);
    } catch (_) {
      return String.fromCharCodes(bytes.where((b) => b != 0));
    }
  }
}
