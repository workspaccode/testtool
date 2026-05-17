import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/logging.dart';
import '../../data/osv/osv_client.dart';
import '../../data/osv/osv_models.dart';
import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';
import 'pubspec_lock_parser.dart';

class ScaPubspecScanner implements Scanner {
  ScaPubspecScanner(this._osv);
  final OsvClient _osv;

  static const _name = 'sca_pubspec';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'SCA — pubspec dependencies (OSV.dev)',
        category: ScanCategory.sca,
        supportedTargets: {TargetKind.sourceDir},
        networkRequired: true,
        estimatedDuration: Duration(seconds: 15),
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
    try {
      final dir = (ctx.target as SourceDirTarget).absolutePath;
      final lockPath = p.join(dir, 'pubspec.lock');
      yield ScanProgress(0.05, phase: 'Reading pubspec.lock');

      if (!await File(lockPath).exists()) {
        yield const ScanLog('No pubspec.lock — run "flutter pub get" first', level: LogLevel.warn);
        yield ScanCompleted(ScannerOutcome(
          scannerName: _name,
          status: ScannerStatus.skipped,
          duration: DateTime.now().difference(started),
          errorMessage: 'pubspec.lock missing',
        ));
        return;
      }

      final packages = (await PubspecLockParser.parseFile(lockPath))
          .where((p) => p.isHosted)
          .toList();
      yield ScanLog('Found ${packages.length} hosted packages to query');
      yield ScanProgress(0.15, phase: 'Querying OSV.dev');

      final batch = packages
          .map((p) => (name: p.name, version: p.version))
          .toList();

      Map<String, List<OsvVulnerability>> results;
      try {
        results = await _osv.queryBatch(batch);
      } catch (e, st) {
        log.e('OSV batch failed: $e');
        yield ScanFailed(e, st);
        yield ScanCompleted(ScannerOutcome(
          scannerName: _name,
          status: ScannerStatus.failed,
          duration: DateTime.now().difference(started),
          errorMessage: e.toString(),
        ));
        return;
      }

      var count = 0;
      var i = 0;
      for (final pkg in packages) {
        i++;
        final key = '${pkg.name}@${pkg.version}';
        final vulns = results[key] ?? const [];
        for (final v in vulns) {
          final finding = _toVulnerability(v, pkg.name, pkg.version);
          count++;
          yield ScanFinding(finding);
        }
        yield ScanProgress(0.15 + 0.85 * (i / packages.length),
            phase: 'Analyzed ${pkg.name}');
      }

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

  Vulnerability _toVulnerability(OsvVulnerability v, String pkgName, String installedVersion) {
    // If OSV returns multiple `affected` entries (multi-package advisory),
    // pick the one that matches our package by name. Falling back to
    // `.first` would surface the wrong fixed-version. Empty ranges is the
    // honest answer when no match is found.
    final affected = v.affected.firstWhere(
      (a) => a.packageName == pkgName,
      orElse: () => OsvAffected(packageName: pkgName, ranges: const []),
    );
    final fixed = affected.firstFixedVersion;
    final cve = v.cveId;
    final ghsa = v.ghsaId;
    final refs = v.references.map((r) => r.url).toList();
    return Vulnerability(
      id: '${v.id}::$pkgName@$installedVersion',
      ruleId: cve ?? ghsa ?? v.id,
      severity: v.severity,
      category: ScanCategory.sca,
      scannerName: _name,
      title: v.summary.isEmpty ? v.id : v.summary,
      description: v.details.isEmpty ? v.summary : v.details,
      remediation: fixed != null
          ? 'Upgrade `$pkgName` to `$fixed` or later.'
          : 'Check advisory references for available fixes.',
      references: refs,
      cveId: cve,
      cvssScore: v.cvssScore,
      affectedPackage: pkgName,
      affectedVersion: installedVersion,
      fixedVersion: fixed,
      detectedAt: DateTime.now(),
    );
  }
}
