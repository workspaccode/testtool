import '../../domain/models/severity.dart';

class ManifestFinding {
  const ManifestFinding({
    required this.ruleId,
    required this.title,
    required this.description,
    required this.severity,
    this.remediation,
    this.cweId,
    this.references = const [],
  });
  final String ruleId;
  final String title;
  final String description;
  final Severity severity;
  final String? remediation;
  final String? cweId;
  final List<String> references;
}

class ManifestRules {
  static List<ManifestFinding> check(String manifestText, {required String toolUsed}) {
    final findings = <ManifestFinding>[];
    final t = manifestText;

    if (_attrTrue(t, 'debuggable')) {
      findings.add(const ManifestFinding(
        ruleId: 'VBY-AND-001',
        title: 'android:debuggable=true in production manifest',
        description:
            'A debuggable application allows attackers to attach a debugger, dump memory, read shared preferences, and inject code. Release builds must set debuggable=false.',
        severity: Severity.high,
        remediation:
            'Remove android:debuggable or set it to false. In Flutter, only the debug build type should have it enabled; verify the release manifest under android/app/src/main/AndroidManifest.xml.',
        cweId: 'CWE-489',
        references: [
          'https://developer.android.com/privacy-and-security/risks/android-debuggable',
        ],
      ));
    }

    if (_attrTrue(t, 'allowBackup')) {
      findings.add(const ManifestFinding(
        ruleId: 'VBY-AND-002',
        title: 'android:allowBackup=true exposes app data via adb backup',
        description:
            'When allowBackup is true, an attacker with USB-debugging or adb access can dump the app\'s private data. Default since Android 6 is true, so it must be explicitly disabled for apps storing secrets.',
        severity: Severity.medium,
        remediation:
            'Set android:allowBackup="false" and android:fullBackupContent="@xml/no_backup" in the <application> tag.',
        cweId: 'CWE-200',
        references: [
          'https://developer.android.com/guide/topics/data/autobackup',
        ],
      ));
    }

    if (_attrTrue(t, 'usesCleartextTraffic')) {
      findings.add(const ManifestFinding(
        ruleId: 'VBY-AND-003',
        title: 'android:usesCleartextTraffic=true allows HTTP',
        description:
            'Cleartext traffic exposes data to MITM. Disabling cleartext forces all HTTP calls through TLS unless explicitly allowed per-domain in network_security_config.',
        severity: Severity.medium,
        remediation:
            'Set android:usesCleartextTraffic="false" and use a network_security_config XML to whitelist development hosts when needed.',
        cweId: 'CWE-319',
        references: [
          'https://developer.android.com/training/articles/security-config',
        ],
      ));
    }

    final exported = _countExportedComponents(t);
    if (exported > 0) {
      findings.add(ManifestFinding(
        ruleId: 'VBY-AND-004',
        title: '$exported component(s) exported without permission guard',
        description:
            'Activities/services/receivers/providers marked android:exported="true" without an android:permission attribute can be invoked by any other app. Verify each export is intentional and protected.',
        severity: Severity.medium,
        remediation:
            'For each exported component, add android:permission with a signature-level permission, or set exported=false if the component should be internal.',
        cweId: 'CWE-926',
        references: [
          'https://developer.android.com/guide/topics/manifest/activity-element#exported',
        ],
      ));
    }

    if (!t.contains('networkSecurityConfig')) {
      findings.add(const ManifestFinding(
        ruleId: 'VBY-AND-005',
        title: 'No network_security_config referenced',
        description:
            'Without a network_security_config XML, the app cannot pin certificates, restrict cleartext per-domain, or enforce trust-anchor policies.',
        severity: Severity.low,
        remediation:
            'Add android:networkSecurityConfig="@xml/network_security_config" to the <application> tag and define pinning + cleartext policies in res/xml/network_security_config.xml.',
        references: [
          'https://developer.android.com/training/articles/security-config',
        ],
      ));
    }

    return findings;
  }

  static bool _attrTrue(String text, String attr) {
    final reAapt = RegExp('A: android:$attr.*?=.*?\\(.*?\\)(0xffffffff)?', dotAll: true);
    final mAapt = reAapt.firstMatch(text);
    if (mAapt != null) {
      final ctx = text.substring(mAapt.start, (mAapt.end + 30).clamp(0, text.length));
      if (ctx.contains('true') || ctx.contains('0xffffffff')) return true;
    }
    final reXml = RegExp('android:$attr\\s*=\\s*"true"');
    return reXml.hasMatch(text);
  }

  static int _countExportedComponents(String text) {
    final aaptPattern = RegExp('A: android:exported.*?=.*?\\(.*?\\)0xffffffff', dotAll: true);
    final xmlPattern = RegExp(r'android:exported\s*=\s*"true"');
    return aaptPattern.allMatches(text).length + xmlPattern.allMatches(text).length;
  }
}

