import 'package:path/path.dart' as p;

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';

class SarifExporter {
  static Map<String, dynamic> export(ScanResult r) {
    final rulesMap = <String, Vulnerability>{};
    for (final f in r.findings) {
      rulesMap.putIfAbsent(f.ruleId, () => f);
    }

    final rootDir = switch (r.target) {
      SourceDirTarget t => t.absolutePath,
      ApkFileTarget t => p.dirname(t.absolutePath),
      _ => '.',
    };

    final rulesList = rulesMap.values.map((f) {
      return {
        'id': f.ruleId,
        'name': f.title,
        'shortDescription': {'text': f.title},
        'fullDescription': {'text': f.description},
        if (f.remediation != null) 'help': {'text': f.remediation},
        'defaultConfiguration': {'level': _sarifLevel(f.severity)},
        'properties': {
          'security-severity': _securitySeverityScore(f.severity),
          if (f.cweId != null) 'cwe': f.cweId,
          if (f.cvssScore != null) 'cvss': f.cvssScore,
          'category': f.category.name,
        },
      };
    }).toList();

    final resultsList = r.findings.map((f) {
      String? relUri;
      if (f.location?.filePath != null) {
        relUri = p.relative(f.location!.filePath, from: rootDir).replaceAll('\\', '/');
      }

      return {
        'ruleId': f.ruleId,
        'level': _sarifLevel(f.severity),
        'message': {'text': f.description},
        if (relUri != null)
          'locations': [
            {
              'physicalLocation': {
                'artifactLocation': {'uri': relUri},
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
    }).toList();

    return {
      '\$schema': 'https://json.schemastore.org/sarif-2.1.0.json',
      'version': '2.1.0',
      'runs': [
        {
          'tool': {
            'driver': {
              'name': 'SecureApps Security Scanner',
              'version': '0.2.0',
              'informationUri': 'https://github.com/secureapps/secureapps',
              'rules': rulesList,
            },
          },
          'results': resultsList,
        }
      ],
    };
  }

  static String _sarifLevel(Severity s) => switch (s) {
        Severity.critical || Severity.high => 'error',
        Severity.medium => 'warning',
        Severity.low || Severity.info => 'note',
      };

  static String _securitySeverityScore(Severity s) => switch (s) {
        Severity.critical => '9.0',
        Severity.high => '7.5',
        Severity.medium => '5.0',
        Severity.low => '2.0',
        Severity.info => '1.0',
      };
}
