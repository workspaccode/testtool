import 'dart:async';
import 'dart:convert';

import 'package:path/path.dart' as p;

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';
import '../base/subprocess_runner.dart';

class SemgrepScanner implements Scanner {
  SemgrepScanner(this._runner, {this.configs = const ['p/dart', 'p/secrets']});
  final SubprocessRunner _runner;
  final List<String> configs;
  static const _name = 'sast_semgrep';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'SAST — semgrep (Dart + secrets rulesets)',
        category: ScanCategory.sast,
        supportedTargets: {TargetKind.sourceDir},
        requiredBinaries: ['semgrep'],
        networkRequired: true,
        estimatedDuration: Duration(seconds: 30),
      );

  @override
  Future<AvailabilityCheck> checkAvailability() async {
    final ok = await _runner.isAvailable('semgrep');
    return AvailabilityCheck(
      available: ok,
      missingBinaries: ok ? const [] : const ['semgrep'],
      message: ok ? null : 'semgrep not found in PATH. Install via "pipx install semgrep".',
      installInstructions: ok ? null : const InstallInstructions(
        toolName: 'semgrep',
        description: 'Semgrep is a fast, open-source static analysis tool. It requires Python 3.8+ on your system.',
        installCommands: [
          'pipx install semgrep',
          'pip install semgrep',
        ],
        docsUrl: 'https://semgrep.dev/docs/getting-started/',
      ),
    );
  }

  @override
  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    final started = DateTime.now();
    final root = (ctx.target as SourceDirTarget).absolutePath;
    yield ScanProgress(0.05, phase: 'Launching semgrep');

    final args = <String>['--json', '--quiet', '--metrics=off'];
    for (final c in configs) {
      args.addAll(['--config', c]);
    }
    args.add(root);

    yield ScanLog('semgrep ${args.join(' ')}');
    final result = await _runner.run(
      'semgrep',
      args,
      workingDirectory: root,
      timeout: const Duration(minutes: 10),
      onStderr: (line) {},
    );

    if (result.exitCode != 0 && result.exitCode != 1) {
      yield ScanLog('semgrep exit ${result.exitCode}: ${result.stderr.trim()}',
          level: LogLevel.warn);
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.failed,
        duration: DateTime.now().difference(started),
        errorMessage: 'semgrep exit ${result.exitCode}',
      ));
      return;
    }

    final findings = _parseJson(result.stdout, root);
    for (final v in findings) {
      yield ScanFinding(v);
    }
    yield ScanProgress(1.0, phase: 'Done');
    yield ScanCompleted(ScannerOutcome(
      scannerName: _name,
      status: ScannerStatus.success,
      duration: DateTime.now().difference(started),
      findingsCount: findings.length,
    ));
  }

  List<Vulnerability> _parseJson(String stdout, String root) {
    if (stdout.trim().isEmpty) return const [];
    Map<String, dynamic> doc;
    try {
      doc = jsonDecode(stdout) as Map<String, dynamic>;
    } catch (_) {
      return const [];
    }
    final results = (doc['results'] as List? ?? []).whereType<Map>().toList();
    return results.map((m) => _toVulnerability(m.cast<String, dynamic>(), root)).toList();
  }

  Vulnerability _toVulnerability(Map<String, dynamic> j, String root) {
    final checkId = j['check_id'] as String? ?? 'semgrep.unknown';
    final path = j['path'] as String? ?? '';
    final start = j['start'] as Map<String, dynamic>? ?? const {};
    final end = j['end'] as Map<String, dynamic>? ?? const {};
    final extra = j['extra'] as Map<String, dynamic>? ?? const {};
    final message = extra['message'] as String? ?? checkId;
    final severityStr = (extra['severity'] as String? ?? 'INFO').toUpperCase();
    final metadata = extra['metadata'] as Map<String, dynamic>? ?? const {};
    final refs = (metadata['references'] as List?)?.whereType<String>().toList() ?? const [];
    final cwe = (metadata['cwe'] as List?)?.cast<dynamic>().firstOrNull?.toString();
    final lines = extra['lines'] as String?;
    final rel = path.startsWith(root) ? p.relative(path, from: root) : path;
    return Vulnerability(
      id: '$checkId::$rel:${start['line']}',
      ruleId: checkId,
      severity: _mapSeverity(severityStr),
      category: ScanCategory.sast,
      scannerName: _name,
      title: checkId.split('.').last,
      description: message,
      remediation: extra['fix'] as String?,
      references: refs,
      cweId: cwe,
      location: Location(
        filePath: rel,
        startLine: start['line'] as int?,
        startColumn: start['col'] as int?,
        endLine: end['line'] as int?,
        endColumn: end['col'] as int?,
      ),
      evidence: lines != null ? Evidence(snippet: lines) : null,
      detectedAt: DateTime.now(),
    );
  }

  Severity _mapSeverity(String s) => switch (s) {
        'CRITICAL' => Severity.critical,
        'ERROR' || 'HIGH' => Severity.high,
        'WARNING' || 'MEDIUM' => Severity.medium,
        'INFO' || 'LOW' => Severity.low,
        _ => Severity.info,
      };
}
