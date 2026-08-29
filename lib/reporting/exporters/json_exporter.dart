import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/vulnerability.dart';

class JsonExporter {
  static Map<String, dynamic> export(ScanResult r) => {
        'runId': r.runId,
        'target': _targetJson(r.target),
        'startedAt': r.startedAt.toIso8601String(),
        'finishedAt': r.finishedAt.toIso8601String(),
        'durationMs': r.finishedAt.difference(r.startedAt).inMilliseconds,
        'counts': {
          'critical': r.counts.critical,
          'high': r.counts.high,
          'medium': r.counts.medium,
          'low': r.counts.low,
          'info': r.counts.info,
          'total': r.counts.total,
        },
        'outcomes': r.outcomes
            .map((o) => {
                  'scanner': o.scannerName,
                  'status': o.status.name,
                  'durationMs': o.duration.inMilliseconds,
                  'findingsCount': o.findingsCount,
                  if (o.errorMessage != null) 'error': o.errorMessage,
                })
            .toList(),
        'findings': r.findings.map(_findingJson).toList(),
        'metadata': r.metadata,
      };

  static Map<String, dynamic> _targetJson(ScanTarget t) => switch (t) {
        SourceDirTarget v => {'kind': 'sourceDir', 'path': v.absolutePath},
        GitUrlTarget v => {'kind': 'gitUrl', 'url': v.url.toString(), if (v.ref != null) 'ref': v.ref},
        ApkFileTarget v => {'kind': 'apkFile', 'path': v.absolutePath, 'sha256': v.sha256},
        LiveDeviceTarget v => {'kind': 'liveDevice', 'serial': v.adbSerial, 'package': v.packageName},
        FileTarget v => {'kind': 'singleFile', 'path': v.absolutePath},
      };

  static Map<String, dynamic> _findingJson(Vulnerability f) => {
        'id': f.id,
        'ruleId': f.ruleId,
        'severity': f.severity.name,
        'category': f.category.name,
        'scanner': f.scannerName,
        'title': f.title,
        'description': f.description,
        if (f.remediation != null) 'remediation': f.remediation,
        'references': f.references,
        if (f.cveId != null) 'cveId': f.cveId,
        if (f.cweId != null) 'cweId': f.cweId,
        if (f.cvssScore != null) 'cvssScore': f.cvssScore,
        if (f.affectedPackage != null) 'package': f.affectedPackage,
        if (f.affectedVersion != null) 'installedVersion': f.affectedVersion,
        if (f.fixedVersion != null) 'fixedVersion': f.fixedVersion,
        if (f.location != null)
          'location': {
            'file': f.location!.filePath,
            if (f.location!.startLine != null) 'line': f.location!.startLine,
            if (f.location!.startColumn != null) 'column': f.location!.startColumn,
          },
        'detectedAt': f.detectedAt.toIso8601String(),
      };
}
