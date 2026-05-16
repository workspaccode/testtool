import 'dart:async';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:glob/glob.dart';
import 'package:glob/list_local_fs.dart';
import 'package:path/path.dart' as p;

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';
import '../sast_dart_analyzer/rule_base.dart';
import 'heuristics/color_contrast.dart';
import 'heuristics/missing_semantics.dart';
import 'heuristics/overflow_detector.dart';
import 'heuristics/rtl_safety.dart';
import 'heuristics/tap_target_size.dart';

class UiUxScanner implements Scanner {
  UiUxScanner({List<DartLintRule>? rules})
      : _rules = rules ??
            <DartLintRule>[
              TapTargetSizeRule(),
              MissingSemanticsRule(),
              RtlSafetyRule(),
              ColorContrastRule(),
              OverflowDetectorRule(),
            ];

  final List<DartLintRule> _rules;
  static const _name = 'uiux';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'UI/UX — Static layout & accessibility heuristics',
        category: ScanCategory.uiux,
        supportedTargets: {TargetKind.sourceDir},
        estimatedDuration: Duration(seconds: 10),
      );

  @override
  Future<AvailabilityCheck> checkAvailability() async =>
      const AvailabilityCheck(available: true);

  @override
  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    final started = DateTime.now();
    try {
      final root = (ctx.target as SourceDirTarget).absolutePath;
      yield ScanProgress(0.05, phase: 'Enumerating Dart files');

      final dartFiles = _findDartFiles(root);
      yield ScanLog('Found ${dartFiles.length} Dart files for UI/UX analysis');

      var count = 0;
      for (var i = 0; i < dartFiles.length; i++) {
        final file = dartFiles[i];
        try {
          final source = await File(file).readAsString();
          final result = parseString(content: source, throwIfDiagnostics: false);
          final unit = result.unit;
          final lineInfo = LineInfo.fromSource(source);
          final sink = RuleSink();
          for (final rule in _rules) {
            try {
              rule.check(unit, lineInfo, file, source, sink);
            } catch (e) {
              yield ScanLog('Rule ${rule.id} failed on $file: $e', level: LogLevel.warn);
            }
          }
          for (final f in sink.findings) {
            count++;
            yield ScanFinding(_toVulnerability(f, root));
          }
        } catch (e) {
          yield ScanLog('Parse failed for $file: $e', level: LogLevel.warn);
        }
        if (i % 10 == 0 || i == dartFiles.length - 1) {
          yield ScanProgress(0.05 + 0.95 * ((i + 1) / dartFiles.length),
              phase: 'Analyzed ${p.basename(file)}');
        }
      }

      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.success,
        duration: DateTime.now().difference(started),
        findingsCount: count,
      ));
    } catch (e, st) {
      yield ScanFailed(e, st);
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.failed,
        duration: DateTime.now().difference(started),
        errorMessage: e.toString(),
      ));
    }
  }

  List<String> _findDartFiles(String root) {
    final libDir = Directory(p.join(root, 'lib'));
    if (!libDir.existsSync()) return const [];
    final glob = Glob('**.dart');
    return glob
        .listSync(root: libDir.path)
        .whereType<File>()
        .map((f) => f.path)
        .where((path) => !path.endsWith('.g.dart') && !path.endsWith('.freezed.dart'))
        .toList()
      ..sort();
  }

  Vulnerability _toVulnerability(RuleFinding f, String root) {
    final rel = p.relative(f.filePath, from: root);
    return Vulnerability(
      id: '${f.ruleId}::$rel:${f.startLine}:${f.startColumn}',
      ruleId: f.ruleId,
      severity: f.severity,
      category: ScanCategory.uiux,
      scannerName: _name,
      title: f.title,
      description: f.description,
      remediation: f.remediation,
      references: f.references,
      location: Location(
        filePath: rel,
        startLine: f.startLine,
        endLine: f.endLine,
        startColumn: f.startColumn,
        endColumn: f.endColumn,
      ),
      evidence: f.snippet != null ? Evidence(snippet: f.snippet) : null,
      detectedAt: DateTime.now(),
    );
  }
}
