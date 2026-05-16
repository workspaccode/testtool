import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';

class MobsfReportMapper {
  static List<Vulnerability> map(
    Map<String, dynamic> report,
    String apkSha,
    String scannerName,
  ) {
    final out = <Vulnerability>[];

    void emit(String section, String key, Map<String, dynamic> entry) {
      final sevStr = (entry['severity'] as String? ?? 'info').toLowerCase();
      final severity = _mapSeverity(sevStr);
      final title = entry['title'] as String? ?? key;
      final description = entry['description'] as String? ??
          entry['desc'] as String? ??
          (entry['rule'] as String? ?? '');
      final cweRaw = entry['cwe'];
      final cweId = cweRaw is String
          ? cweRaw
          : cweRaw is Map
              ? (cweRaw['id'] as String?)
              : null;
      out.add(Vulnerability(
        id: 'MOBSF-$section-$key::$apkSha',
        ruleId: 'MOBSF-${section.toUpperCase()}-$key',
        severity: severity,
        category: ScanCategory.mast,
        scannerName: scannerName,
        title: '[MobSF/$section] $title',
        description: description.isEmpty ? key : description,
        cweId: cweId,
        detectedAt: DateTime.now(),
      ));
    }

    final codeAnalysis = report['code_analysis'];
    if (codeAnalysis is Map) {
      final findings = codeAnalysis['findings'];
      if (findings is Map) {
        findings.forEach((k, v) {
          if (v is Map) emit('code', k.toString(), v.cast<String, dynamic>());
        });
      }
    }

    final manifestAnalysis = report['manifest_analysis'];
    if (manifestAnalysis is Map) {
      final list = manifestAnalysis['manifest_findings'] ?? manifestAnalysis['findings'];
      if (list is List) {
        for (final item in list) {
          if (item is Map) {
            final key = (item['rule'] ?? item['title'] ?? 'manifest_${out.length}').toString();
            emit('manifest', key, item.cast<String, dynamic>());
          }
        }
      }
    }

    final permissions = report['permissions'];
    if (permissions is Map) {
      permissions.forEach((perm, info) {
        if (info is Map) {
          final status = (info['status'] as String? ?? '').toLowerCase();
          if (status == 'dangerous' || status == 'signatureorsystem') {
            out.add(Vulnerability(
              id: 'MOBSF-PERM-$perm::$apkSha',
              ruleId: 'MOBSF-PERM-${perm.toString().split('.').last}',
              severity: status == 'signatureorsystem' ? Severity.high : Severity.medium,
              category: ScanCategory.mast,
              scannerName: scannerName,
              title: '[MobSF/permission] ${info['info'] ?? perm}',
              description: (info['description'] as String?) ?? perm.toString(),
              detectedAt: DateTime.now(),
            ));
          }
        }
      });
    }

    final tracker = report['trackers'];
    if (tracker is Map) {
      final list = tracker['trackers'];
      if (list is List) {
        for (final t in list) {
          if (t is Map) {
            out.add(Vulnerability(
              id: 'MOBSF-TRK-${t['name']}::$apkSha',
              ruleId: 'MOBSF-TRACKER',
              severity: Severity.low,
              category: ScanCategory.mast,
              scannerName: scannerName,
              title: '[MobSF/tracker] ${t['name']}',
              description: (t['categories'] as List?)?.join(', ') ?? 'Third-party tracker present.',
              detectedAt: DateTime.now(),
            ));
          }
        }
      }
    }

    return out;
  }

  static Severity _mapSeverity(String s) => switch (s) {
        'high' || 'critical' => Severity.high,
        'warning' || 'medium' => Severity.medium,
        'good' || 'low' => Severity.low,
        'secure' => Severity.info,
        _ => Severity.info,
      };
}
