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
