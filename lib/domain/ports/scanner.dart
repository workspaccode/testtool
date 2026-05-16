import '../models/scan_target.dart';
import '../models/scanner_capability.dart';
import '../models/scan_result.dart';
import '../models/vulnerability.dart';

enum LogLevel { debug, info, warn, error }

sealed class ScanEvent {
  const ScanEvent();
}

class ScanLog extends ScanEvent {
  const ScanLog(this.line, {this.level = LogLevel.info});
  final String line;
  final LogLevel level;
}

class ScanProgress extends ScanEvent {
  const ScanProgress(this.fraction, {this.phase});
  final double fraction;
  final String? phase;
}

class ScanFinding extends ScanEvent {
  const ScanFinding(this.finding);
  final Vulnerability finding;
}

class ScanCompleted extends ScanEvent {
  const ScanCompleted(this.outcome);
  final ScannerOutcome outcome;
}

class ScanFailed extends ScanEvent {
  const ScanFailed(this.error, this.stackTrace);
  final Object error;
  final StackTrace stackTrace;
}

class ScannerUnavailable extends ScanEvent {
  const ScannerUnavailable({
    required this.scannerName,
    required this.message,
    this.installInstructions,
  });
  final String scannerName;
  final String message;
  final InstallInstructions? installInstructions;
}

class ScanContext {
  const ScanContext({required this.target, required this.workDir});
  final ScanTarget target;
  final String workDir;
}

abstract class Scanner {
  ScannerCapability get capability;

  Future<AvailabilityCheck> checkAvailability();

  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  Stream<ScanEvent> scan(ScanContext ctx);
}
