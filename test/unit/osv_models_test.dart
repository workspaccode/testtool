import 'package:flutter_test/flutter_test.dart';
import 'package:secureapps/data/osv/osv_models.dart';
import 'package:secureapps/domain/models/severity.dart';

void main() {
  group('OsvVulnerability', () {
    test('parses minimal payload', () {
      final v = OsvVulnerability.fromJson({
        'id': 'GHSA-abcd-1234-efgh',
        'summary': 'Header injection',
        'details': 'Vulnerable to ...',
        'aliases': ['CVE-2024-12345', 'GHSA-abcd-1234-efgh'],
        'severity': [],
        'affected': [],
        'references': [
          {'type': 'WEB', 'url': 'https://example.com/advisory'},
        ],
      });
      expect(v.id, 'GHSA-abcd-1234-efgh');
      expect(v.cveId, 'CVE-2024-12345');
      expect(v.ghsaId, 'GHSA-abcd-1234-efgh');
      expect(v.references.length, 1);
    });

    test('maps database_specific.severity to Severity enum', () {
      final v = OsvVulnerability.fromJson({
        'id': 'GHSA-x',
        'summary': '',
        'details': '',
        'aliases': [],
        'severity': [],
        'affected': [],
        'references': [],
        'database_specific': {'severity': 'CRITICAL'},
      });
      expect(v.severity, Severity.critical);
    });

    test('parses CVSS v3 vector and computes base score', () {
      final v = OsvVulnerability.fromJson({
        'id': 'GHSA-y',
        'summary': '',
        'details': '',
        'aliases': [],
        'severity': [
          {
            'type': 'CVSS_V3',
            'score': 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H',
          },
        ],
        'affected': [],
        'references': [],
      });
      expect(v.cvssScore, isNotNull);
      expect(v.cvssScore!, greaterThan(9.0));
      expect(v.severity, Severity.critical);
    });

    test('extracts firstFixedVersion from affected ranges', () {
      final v = OsvVulnerability.fromJson({
        'id': 'GHSA-z',
        'summary': '',
        'details': '',
        'aliases': [],
        'severity': [],
        'affected': [
          {
            'package': {'name': 'http', 'ecosystem': 'Pub'},
            'ranges': [
              {
                'type': 'SEMVER',
                'events': [
                  {'introduced': '0'},
                  {'fixed': '0.13.4'},
                ],
              },
            ],
          },
        ],
        'references': [],
      });
      expect(v.affected.first.firstFixedVersion, '0.13.4');
    });
  });
}
