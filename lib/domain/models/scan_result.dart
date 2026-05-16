import 'scan_target.dart';
import 'vulnerability.dart';

enum ScannerStatus { success, partial, failed, skipped }

class ScannerOutcome {
  const ScannerOutcome({
    required this.scannerName,
    required this.status,
    required this.duration,
    this.errorMessage,
    this.findingsCount = 0,
  });
  final String scannerName;
  final ScannerStatus status;
  final String? errorMessage;
  final Duration duration;
  final int findingsCount;
}

class SeverityCounts {
  const SeverityCounts({
    this.critical = 0,
    this.high = 0,
    this.medium = 0,
    this.low = 0,
    this.info = 0,
  });
  final int critical;
  final int high;
  final int medium;
  final int low;
  final int info;

  int get total => critical + high + medium + low + info;
}

class ScanResult {
  const ScanResult({
    required this.runId,
    required this.target,
    required this.startedAt,
    required this.finishedAt,
    required this.outcomes,
    required this.findings,
    required this.counts,
    this.metadata = const {},
  });

  final String runId;
  final ScanTarget target;
  final DateTime startedAt;
  final DateTime finishedAt;
  final List<ScannerOutcome> outcomes;
  final List<Vulnerability> findings;
  final SeverityCounts counts;
  final Map<String, dynamic> metadata;
}
