import '../../domain/models/scan_result.dart';
import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';

class SarifExporter {
  static Map<String, dynamic> export(ScanResult r) {
    final byScanner = <String, List<Vulnerability>>{};
    for (final f in r.findings) {
      byScanner.putIfAbsent(f.scannerName, () => []).add(f);
    }

    final runs = byScanner.entries.map((entry) {
      final scannerName = entry.key;
      final findings = entry.value;
      final rules = <String, Vulnerability>{};
      for (final f in findings) {
        rules.putIfAbsent(f.ruleId, () => f);
      }
      return {
        'tool': {
          'driver': {
            'name': scannerName,
            'informationUri': 'https://github.com/secureapps/secureapps',
            'rules': rules.values
                .map((f) => {
                      'id': f.ruleId,
                      'name': f.title,
                      'shortDescription': {'text': f.title},
                      'fullDescription': {'text': f.description},
                      if (f.remediation != null)
                        'help': {'text': f.remediation},
                      'defaultConfiguration': {'level': _sarifLevel(f.severity)},
                      'properties': {
                        if (f.cweId != null) 'cwe': f.cweId,
                        if (f.cvssScore != null) 'cvss': f.cvssScore,
                        'category': f.category.name,
                      },
                    })
                .toList(),
          },
        },
        'results': findings.map((f) {
          return {
            'ruleId': f.ruleId,
            'level': _sarifLevel(f.severity),
            'message': {'text': f.description},
            if (f.location != null)
              'locations': [
                {
                  'physicalLocation': {
                    'artifactLocation': {'uri': f.location!.filePath},
                    if (f.location!.startLine != null)
                      'region': {
                        'startLine': f.location!.startLine,
                        if (f.location!.startColumn != null) 'startColumn': f.location!.startColumn,
                        if (f.location!.endLine != null) 'endLine': f.location!.endLine,
                        if (f.location!.endColumn != null) 'endColumn': f.location!.endColumn,
                        if (f.evidence?.snippet != null)
                          'snippet': {'text': f.evidence!.snippet},
                      },
                  },
                },
              ],
            'properties': {
              if (f.cveId != null) 'cveId': f.cveId,
              if (f.affectedPackage != null) 'package': f.affectedPackage,
              if (f.affectedVersion != null) 'installedVersion': f.affectedVersion,
              if (f.fixedVersion != null) 'fixedVersion': f.fixedVersion,
            },
          };
        }).toList(),
      };
    }).toList();

    return {
      '\$schema': 'https://json.schemastore.org/sarif-2.1.0.json',
      'version': '2.1.0',
      'runs': runs,
    };
  }

  static String _sarifLevel(Severity s) => switch (s) {
        Severity.critical || Severity.high => 'error',
        Severity.medium => 'warning',
        Severity.low || Severity.info => 'note',
      };
}

