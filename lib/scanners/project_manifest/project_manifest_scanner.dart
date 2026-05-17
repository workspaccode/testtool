import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';
import '../mast_apktool/manifest_rules.dart';

/// Reads `android/app/src/main/AndroidManifest.xml` and any other manifest
/// merge sources directly from the Flutter project. Reuses ManifestRules so
/// the same checks run whether the input is an APK or the source folder.
class ProjectManifestScanner implements Scanner {
  ProjectManifestScanner();
  static const _name = 'project_manifest';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'Project — AndroidManifest checks (source-side)',
        category: ScanCategory.mast,
        supportedTargets: {TargetKind.sourceDir},
        estimatedDuration: Duration(seconds: 3),
      );

  @override
  Future<AvailabilityCheck> checkAvailability() async =>
      const AvailabilityCheck(available: true);

  @override
  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    final started = DateTime.now();
    final root = (ctx.target as SourceDirTarget).absolutePath;
    final manifestCandidates = <String>[
      p.join(root, 'android', 'app', 'src', 'main', 'AndroidManifest.xml'),
      p.join(root, 'android', 'app', 'src', 'debug', 'AndroidManifest.xml'),
      p.join(root, 'android', 'app', 'src', 'profile', 'AndroidManifest.xml'),
    ];

    var count = 0;
    var found = false;
    try {
      for (final path in manifestCandidates) {
        final f = File(path);
        if (!await f.exists()) continue;
        found = true;
        final variant = p.relative(path, from: root);
        yield ScanLog('Scanning $variant');
        String xml;
        try {
          xml = await f.readAsString();
        } catch (e) {
          yield ScanLog('Failed to read $variant: $e', level: LogLevel.warn);
          continue;
        }
        final findings = ManifestRules.check(xml, toolUsed: 'project-source');
        for (final f in findings) {
          count++;
          yield ScanFinding(Vulnerability(
            id: '${f.ruleId}::$variant',
            ruleId: f.ruleId,
            severity: f.severity,
            category: ScanCategory.mast,
            scannerName: _name,
            title: '${f.title} (in $variant)',
            description: f.description,
            remediation: f.remediation,
            references: f.references,
            cweId: f.cweId,
            location: Location(filePath: variant),
            detectedAt: DateTime.now(),
          ));
        }
      }
      if (!found) {
        yield const ScanLog(
          'No AndroidManifest.xml found. Project may be iOS-only or non-Flutter-Android.',
          level: LogLevel.info,
        );
      }
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: found ? ScannerStatus.success : ScannerStatus.skipped,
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
}
