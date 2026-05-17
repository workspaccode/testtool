import 'dart:async';

import 'package:path/path.dart' as p;

import '../../data/apk/apk_inspector.dart';
import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';
import '../base/subprocess_runner.dart';
import 'aapt_decoder.dart';
import 'manifest_rules.dart';

class ApktoolScanner implements Scanner {
  ApktoolScanner(SubprocessRunner runner) : _decoder = AaptDecoder(runner);
  final AaptDecoder _decoder;
  static const _name = 'mast_apktool';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'MAST — APK metadata + AndroidManifest checks',
        category: ScanCategory.mast,
        supportedTargets: {TargetKind.apkFile},
        requiredBinaries: ['aapt2 or aapt or apktool (optional)'],
        estimatedDuration: Duration(seconds: 30),
      );

  @override
  Future<AvailabilityCheck> checkAvailability() async {
    return const AvailabilityCheck(available: true);
  }

  @override
  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    final started = DateTime.now();
    final target = ctx.target as ApkFileTarget;
    try {
      yield ScanProgress(0.05, phase: 'Inspecting APK');
      final summary = await ApkInspector.inspect(target.absolutePath);
      yield ScanLog(
        'APK ${(summary.sizeBytes / 1024 / 1024).toStringAsFixed(1)} MB · '
        '${summary.entryCount} entries · '
        'ABIs ${summary.abis.join(",")} · '
        'Flutter ${summary.isFlutterApp ? "yes" : "no"} · '
        'v1=${summary.hasV1Signature} v2/v3=${summary.hasV2OrV3Signature}',
      );

      var count = 0;
      if (!summary.hasV2OrV3Signature) {
        count++;
        yield ScanFinding(_signatureFinding(target));
      }

      for (final v in _binaryFindings(summary, target)) {
        count++;
        yield ScanFinding(v);
      }

      yield ScanProgress(0.4, phase: 'Decoding AndroidManifest');
      final manifest = await _decoder.decode(target.absolutePath);
      if (manifest == null) {
        yield ScanLog(
          'No aapt2/aapt/apktool found — skipping deep manifest rules. '
          'Install via "winget install Google.PlatformTools" or apktool jar.',
          level: LogLevel.warn,
        );
        count++;
        yield ScanFinding(Vulnerability(
          id: 'VBY-AND-INFO::${target.sha256}',
          ruleId: 'VBY-AND-INFO',
          severity: Severity.info,
          category: ScanCategory.mast,
          scannerName: _name,
          title: 'Manifest decoder unavailable',
          description:
              'Install aapt2 (Android Platform-Tools / build-tools) or apktool to enable deep manifest scanning (debuggable, allowBackup, cleartextTraffic, exported components).',
          location: Location(filePath: p.basename(target.absolutePath)),
          detectedAt: DateTime.now(),
        ));
      } else {
        yield ScanLog('Manifest decoded via ${manifest.usedTool}');
        final findings = ManifestRules.check(manifest.xml, toolUsed: manifest.usedTool);
        for (final f in findings) {
          count++;
          yield ScanFinding(_toVulnerability(f, target));
        }
      }

      yield ScanProgress(1.0, phase: 'Done');
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.success,
        duration: DateTime.now().difference(started),
        findingsCount: count,
      ));
    } catch (e, st) {
      yield ScanFailed(e, st);
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.failed,
        duration: DateTime.now().difference(started),
        errorMessage: e.toString(),
      ));
    }
  }

  List<Vulnerability> _binaryFindings(ApkSummary summary, ApkFileTarget target) {
    final out = <Vulnerability>[];
    final base = p.basename(target.absolutePath);

    if (summary.signedWithDebugCert) {
      out.add(Vulnerability(
        id: 'VBY-SIG-002::${target.sha256}',
        ruleId: 'VBY-SIG-002',
        severity: Severity.critical,
        category: ScanCategory.mast,
        scannerName: _name,
        title: 'APK signed with the Android debug certificate',
        description:
            'The signing cert contains "Android Debug" — this is the public debug key shipped with Android Studio. Anyone can build and sign drop-in updates that overwrite this app. Never ship a release with the debug cert.',
        remediation: 'Generate a release keystore (keytool -genkey -v -keystore release.jks) and configure signingConfig "release" in build.gradle.',
        cweId: 'CWE-321',
        references: const [
          'https://developer.android.com/studio/publish/app-signing',
        ],
        location: Location(filePath: '$base/META-INF/'),
        detectedAt: DateTime.now(),
      ));
    }

    if (summary.usesAddJavascriptInterface) {
      out.add(Vulnerability(
        id: 'VBY-WEB-002::${target.sha256}',
        ruleId: 'VBY-WEB-002',
        severity: Severity.high,
        category: ScanCategory.mast,
        scannerName: _name,
        title: 'addJavascriptInterface usage detected in DEX',
        description:
            'addJavascriptInterface lets web JS call native Java/Kotlin objects. On API < 17 (or when not gated to a known origin) this enables RCE via a loaded web page.',
        remediation: 'Restrict the WebView to a known origin, only add interfaces for compiled-in content, and never on user-supplied URLs.',
        cweId: 'CWE-749',
        references: const [
          'https://developer.android.com/reference/android/webkit/WebView#addJavascriptInterface(java.lang.Object,%20java.lang.String)',
        ],
        location: Location(filePath: '$base/classes*.dex'),
        detectedAt: DateTime.now(),
      ));
    }

    if (summary.suspiciousStrings.isNotEmpty) {
      out.add(Vulnerability(
        id: 'VBY-NET-003::${target.sha256}',
        ruleId: 'VBY-NET-003',
        severity: Severity.medium,
        category: ScanCategory.mast,
        scannerName: _name,
        title: '${summary.suspiciousStrings.length} cleartext http:// URL(s) embedded in DEX',
        description:
            'http:// endpoints found in compiled code:\n  ${summary.suspiciousStrings.take(10).join("\n  ")}',
        remediation: 'Move all endpoints to https:// or pin them in network_security_config.',
        cweId: 'CWE-319',
        location: Location(filePath: '$base/classes*.dex'),
        evidence: Evidence(snippet: summary.suspiciousStrings.join('\n')),
        detectedAt: DateTime.now(),
      ));
    }

    if (summary.assetSecretsFound.isNotEmpty) {
      out.add(Vulnerability(
        id: 'VBY-SEC-002::${target.sha256}',
        ruleId: 'VBY-SEC-002',
        severity: Severity.critical,
        category: ScanCategory.mast,
        scannerName: _name,
        title: 'Hardcoded secret(s) found in bundled assets',
        description:
            'Secret-shaped strings detected in APK asset / config files:\n  ${summary.assetSecretsFound.join("\n  ")}',
        remediation: 'Remove credentials from bundled assets. Rotate the leaked values. Fetch tokens from a backend at runtime instead of embedding.',
        cweId: 'CWE-798',
        location: Location(filePath: base),
        evidence: Evidence(snippet: summary.assetSecretsFound.join('\n')),
        detectedAt: DateTime.now(),
      ));
    }

    return out;
  }

  Vulnerability _signatureFinding(ApkFileTarget target) => Vulnerability(
        id: 'VBY-SIG-001::${target.sha256}',
        ruleId: 'VBY-SIG-001',
        severity: Severity.medium,
        category: ScanCategory.mast,
        scannerName: _name,
        title: 'APK missing v2/v3 signature block',
        description:
            'APK is only signed with the legacy v1 (JAR) signing scheme. v1 alone is vulnerable to Janus (CVE-2017-13156) on Android 5/6 and provides weaker integrity guarantees than v2/v3.',
        remediation: 'Re-sign the APK with apksigner using --v2-signing-enabled true --v3-signing-enabled true.',
        references: const [
          'https://source.android.com/docs/security/features/apksigning/v2',
          'https://nvd.nist.gov/vuln/detail/CVE-2017-13156',
        ],
        location: Location(filePath: p.basename(target.absolutePath)),
        detectedAt: DateTime.now(),
      );

  Vulnerability _toVulnerability(ManifestFinding f, ApkFileTarget target) => Vulnerability(
        id: '${f.ruleId}::${target.sha256}',
        ruleId: f.ruleId,
        severity: f.severity,
        category: ScanCategory.mast,
        scannerName: _name,
        title: f.title,
        description: f.description,
        remediation: f.remediation,
        references: f.references,
        cweId: f.cweId,
        location: Location(filePath: '${p.basename(target.absolutePath)}/AndroidManifest.xml'),
        detectedAt: DateTime.now(),
      );
}
