import 'dart:async';

import '../core/logging.dart';
import '../domain/models/scan_result.dart';
import '../domain/models/scan_target.dart';
import '../domain/models/severity.dart';
import '../domain/models/vulnerability.dart';
import '../domain/ports/scanner.dart';
import '../scanners/registry.dart';
import 'progress_bus.dart';

class ScanOrchestrator {
  ScanOrchestrator(this.registry, this.bus);
  final ScannerRegistry registry;
  final ProgressBus bus;

  Future<ScanResult> run(ScanTarget target) async {
    final runId = DateTime.now().microsecondsSinceEpoch.toString();
    final started = DateTime.now();
    final scanners = registry.instantiate().where((s) => s.canHandle(target)).toList();

    final findings = <Vulnerability>[];
    final outcomes = <ScannerOutcome>[];

    log.i('Orchestrator: ${scanners.length} scanners apply to ${target.kind.name}');

    final ctx = ScanContext(target: target, workDir: _resolveWorkDir(target));

    await Future.wait(scanners.map((scanner) async {
      final avail = await scanner.checkAvailability();
      if (!avail.available) {
        outcomes.add(ScannerOutcome(
          scannerName: scanner.capability.name,
          status: ScannerStatus.skipped,
          duration: Duration.zero,
          errorMessage: avail.message ?? 'unavailable',
        ));
        bus.emit(
          scanner.capability.name,
          ScanLog('Skipped: ${avail.message ?? "unavailable"}', level: LogLevel.warn),
        );
        bus.emit(
          scanner.capability.name,
          ScannerUnavailable(
            scannerName: scanner.capability.name,
            message: avail.message ?? 'unavailable',
            installInstructions: avail.installInstructions,
          ),
        );
        return;
      }
      try {
        await for (final ev in scanner.scan(ctx)) {
          bus.emit(scanner.capability.name, ev);
          switch (ev) {
            case ScanFinding(:final finding):
              findings.add(finding);
            case ScanCompleted(:final outcome):
              outcomes.add(outcome);
            case ScanFailed(:final error, :final stackTrace):
              log.e('${scanner.capability.name} failed: $error', error: error, stackTrace: stackTrace);
            case ScanLog():
            case ScanProgress():
            case ScannerUnavailable():
              break;
          }
        }
      } catch (e, st) {
        log.e('${scanner.capability.name} threw: $e');
        outcomes.add(ScannerOutcome(
          scannerName: scanner.capability.name,
          status: ScannerStatus.failed,
          duration: Duration.zero,
          errorMessage: e.toString(),
        ));
        bus.emit(scanner.capability.name, ScanFailed(e, st));
      }
    }));

    return ScanResult(
      runId: runId,
      target: target,
      startedAt: started,
      finishedAt: DateTime.now(),
      outcomes: outcomes,
      findings: findings,
      counts: _countSeverities(findings),
    );
  }

  String _resolveWorkDir(ScanTarget target) => switch (target) {
        SourceDirTarget t => t.absolutePath,
        ApkFileTarget t => t.absolutePath,
        LiveDeviceTarget _ => '.',
        _ => '.',
      };

  SeverityCounts _countSeverities(List<Vulnerability> findings) {
    var c = 0, h = 0, m = 0, l = 0, i = 0;
    for (final f in findings) {
      switch (f.severity) {
        case Severity.critical:
          c++;
        case Severity.high:
          h++;
        case Severity.medium:
          m++;
        case Severity.low:
          l++;
        case Severity.info:
          i++;
      }
    }
    return SeverityCounts(critical: c, high: h, medium: m, low: l, info: i);
  }
}
