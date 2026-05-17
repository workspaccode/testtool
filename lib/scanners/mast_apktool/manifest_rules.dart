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

    final exportedProviders = RegExp(
            r'<provider\b[^>]*android:exported\s*=\s*"true"',
            dotAll: true)
        .allMatches(t)
        .length;
    if (exportedProviders > 0) {
      findings.add(ManifestFinding(
        ruleId: 'VBY-AND-006',
        title: '$exportedProviders content provider(s) exported',
        description:
            'Exported ContentProviders without grantUriPermissions + readPermission/writePermission allow any installed app to query or modify your data.',
        severity: Severity.high,
        remediation:
            'Set exported=false unless cross-app sharing is required. Otherwise add signature-level android:readPermission and android:writePermission.',
        cweId: 'CWE-926',
        references: [
          'https://developer.android.com/guide/topics/manifest/provider-element',
        ],
      ));
    }

    if (RegExp(r'android:taskAffinity\s*=\s*"[^"]+"').hasMatch(t)) {
      findings.add(const ManifestFinding(
        ruleId: 'VBY-AND-007',
        title: 'Custom android:taskAffinity declared',
        description:
            'Custom taskAffinity values enable StrandHogg-class task hijacking on Android 8 and earlier. A malicious app declaring the same affinity can intercept your activity stack.',
        severity: Severity.medium,
        remediation:
            'Remove the taskAffinity attribute or set it to an empty string. Always set android:launchMode="singleTask" or "singleInstance" only when you understand the task model.',
        references: [
          'https://promon.co/strandhogg',
        ],
      ));
    }

    if (!RegExp(r'android:fullBackupContent\s*=').hasMatch(t) &&
        !RegExp(r'android:dataExtractionRules\s*=').hasMatch(t)) {
      findings.add(const ManifestFinding(
        ruleId: 'VBY-AND-008',
        title: 'No fullBackupContent / dataExtractionRules rules defined',
        description:
            'Without explicit backup rules, all app data (including auth tokens, cached files) ends up in Auto Backup or Google Drive backup. Personal data can leak to user-controlled cloud storage.',
        severity: Severity.low,
        remediation:
            'Define res/xml/backup_rules.xml with <exclude> tags for sensitive paths and reference via android:fullBackupContent (API < 31) and android:dataExtractionRules (API 31+).',
        references: [
          'https://developer.android.com/guide/topics/data/autobackup',
        ],
      ));
    }

    if (RegExp(r'protectionLevel\s*=\s*"normal"').hasMatch(t)) {
      findings.add(const ManifestFinding(
        ruleId: 'VBY-AND-009',
        title: 'Custom permission with protectionLevel="normal"',
        description:
            'normal-level custom permissions are auto-granted to any app at install time, making them useless as access control.',
        severity: Severity.medium,
        remediation:
            'Use protectionLevel="signature" so only apps signed with the same key can hold the permission.',
        cweId: 'CWE-732',
      ));
    }

    final dangerousPerms = RegExp(
      r'android\.permission\.(WRITE_EXTERNAL_STORAGE|REQUEST_INSTALL_PACKAGES|SYSTEM_ALERT_WINDOW|BIND_ACCESSIBILITY_SERVICE|RECEIVE_SMS|READ_SMS|READ_CONTACTS|RECORD_AUDIO|ACCESS_FINE_LOCATION)',
    ).allMatches(t).map((m) => m.group(0)).whereType<String>().toSet();
    if (dangerousPerms.isNotEmpty) {
      findings.add(ManifestFinding(
        ruleId: 'VBY-AND-010',
        title: 'Sensitive permission(s) declared: ${dangerousPerms.length}',
        description:
            'Declared sensitive permissions: ${dangerousPerms.join(", ")}. Each needs runtime prompt and justification under Play Store policy.',
        severity: Severity.info,
        remediation:
            'Verify each permission is actually needed. Use scoped storage / photo picker / SMS retriever API to drop these where possible.',
        references: [
          'https://developer.android.com/guide/topics/permissions/overview',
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

