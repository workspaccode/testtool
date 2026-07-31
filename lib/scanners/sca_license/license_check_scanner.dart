import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';

/// Restrictive licenses that may conflict with proprietary or MIT-licensed
/// projects. The scanner flags any dependency using one of these so the
/// developer can make an informed decision.
const _restrictiveLicenses = <String>{
  'GPL-2.0',
  'GPL-3.0',
  'AGPL-3.0',
  'LGPL-2.1',
  'LGPL-3.0',
  'SSPL-1.0',
  'EUPL-1.1',
  'EUPL-1.2',
  'CPAL-1.0',
  'OSL-3.0',
  'RPL-1.5',
  'CECILL-2.1',
};

/// Known permissive / no-concern licenses.
// ignore: unused_element
const _permissiveLicenses = <String>{
  'MIT',
  'BSD-2-Clause',
  'BSD-3-Clause',
  'Apache-2.0',
  'ISC',
  'Zlib',
  'Unlicense',
  'CC0-1.0',
  'BlueOak-1.0.0',
  'BSL-1.0',
  '0BSD',
};

class LicenseCheckScanner implements Scanner {
  static const _name = 'sca_license';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'SCA — License compliance check',
        category: ScanCategory.sca,
        supportedTargets: {TargetKind.sourceDir},
        estimatedDuration: Duration(seconds: 8),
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
    try {
      final root = (ctx.target as SourceDirTarget).absolutePath;
      yield ScanProgress(0.05, phase: 'Reading pubspec.lock');

      final lockPath = p.join(root, 'pubspec.lock');
      if (!await File(lockPath).exists()) {
        yield const ScanLog('No pubspec.lock — skipping license check',
            level: LogLevel.warn);
        yield ScanCompleted(ScannerOutcome(
          scannerName: _name,
          status: ScannerStatus.skipped,
          duration: DateTime.now().difference(started),
          errorMessage: 'pubspec.lock missing',
        ));
        return;
      }

      final lockContent = await File(lockPath).readAsString();
      final doc = loadYaml(lockContent);
      if (doc is! YamlMap) {
        yield const ScanLog('pubspec.lock not valid YAML', level: LogLevel.error);
        yield ScanCompleted(ScannerOutcome(
          scannerName: _name,
          status: ScannerStatus.failed,
          duration: DateTime.now().difference(started),
          errorMessage: 'Invalid YAML',
        ));
        return;
      }

      final packages = doc['packages'] as YamlMap?;
      if (packages == null) {
        yield ScanCompleted(ScannerOutcome(
          scannerName: _name,
          status: ScannerStatus.success,
          duration: DateTime.now().difference(started),
        ));
        return;
      }

      // Collect hosted packages
      final hostedPkgs = <String, String>{};
      for (final entry in packages.entries) {
        final name = entry.key.toString();
        final spec = entry.value;
        if (spec is! YamlMap) continue;
        final source = spec['source']?.toString() ?? '';
        if (source != 'hosted') continue;
        final version = spec['version']?.toString() ?? '0.0.0';
        hostedPkgs[name] = version;
      }

      yield ScanLog('Checking licenses for ${hostedPkgs.length} hosted packages');
      yield ScanProgress(0.15, phase: 'Scanning package caches for LICENSE files');

      // Try to find cached packages in the pub cache
      final pubCacheDir = _findPubCacheDir();
      var count = 0;
      var i = 0;

      for (final entry in hostedPkgs.entries) {
        i++;
        final pkgName = entry.key;
        final pkgVersion = entry.value;

        final licenseText = _readLicenseFromCache(pubCacheDir, pkgName, pkgVersion);
        final detected = _detectLicense(licenseText);

        if (detected == null && licenseText == null) {
          count++;
          yield ScanFinding(Vulnerability(
            id: 'LIC-UNKNOWN::$pkgName@$pkgVersion',
            ruleId: 'VBY-LIC-001',
            severity: Severity.info,
            category: ScanCategory.sca,
            scannerName: _name,
            title: 'Unknown license for $pkgName',
            description:
                'Could not determine the license for package `$pkgName@$pkgVersion`. '
                'Verify manually at https://pub.dev/packages/$pkgName/license',
            remediation: 'Check the package page on pub.dev and verify the license is compatible with your project.',
            references: ['https://pub.dev/packages/$pkgName/license'],
            affectedPackage: pkgName,
            affectedVersion: pkgVersion,
            detectedAt: DateTime.now(),
          ));
        } else if (detected != null && _restrictiveLicenses.contains(detected)) {
          count++;
          yield ScanFinding(Vulnerability(
            id: 'LIC-RESTRICT::$pkgName@$pkgVersion',
            ruleId: 'VBY-LIC-002',
            severity: Severity.medium,
            category: ScanCategory.sca,
            scannerName: _name,
            title: 'Restrictive license ($detected) in $pkgName',
            description:
                'Package `$pkgName@$pkgVersion` uses the `$detected` license which '
                'has copyleft obligations. This may require you to open-source your '
                'entire application or comply with specific distribution requirements.',
            remediation:
                'Review the $detected obligations. Consider replacing `$pkgName` with '
                'a permissively-licensed alternative, or consult legal counsel.',
            references: [
              'https://pub.dev/packages/$pkgName/license',
              'https://choosealicense.com/licenses/${detected.toLowerCase()}/',
            ],
            affectedPackage: pkgName,
            affectedVersion: pkgVersion,
            detectedAt: DateTime.now(),
          ));
        }
        // Permissive licenses are not reported (they're fine).

        if (i % 20 == 0 || i == hostedPkgs.length) {
          yield ScanProgress(0.15 + 0.85 * (i / hostedPkgs.length),
              phase: 'License: $pkgName');
        }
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

  /// Locate the pub cache directory.
  String? _findPubCacheDir() {
    final envCache = Platform.environment['PUB_CACHE'];
    if (envCache != null && Directory(envCache).existsSync()) return envCache;

    if (Platform.isWindows) {
      final appData = Platform.environment['LOCALAPPDATA'];
      if (appData != null) {
        final d = p.join(appData, 'Pub', 'Cache', 'hosted');
        if (Directory(d).existsSync()) return d;
      }
    }

    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home != null) {
      final d = p.join(home, '.pub-cache', 'hosted');
      if (Directory(d).existsSync()) return d;
    }
    return null;
  }

  /// Read LICENSE file from pub cache for a given package + version.
  String? _readLicenseFromCache(String? cacheDir, String name, String version) {
    if (cacheDir == null) return null;

    // Pub cache structure: <cache>/pub.dev/<name>-<version>/LICENSE
    final candidates = [
      p.join(cacheDir, 'pub.dev', '$name-$version', 'LICENSE'),
      p.join(cacheDir, 'pub.dev', '$name-$version', 'LICENSE.md'),
      p.join(cacheDir, 'pub.dev', '$name-$version', 'LICENCE'),
      p.join(cacheDir, 'pub.dartlang.org', '$name-$version', 'LICENSE'),
    ];

    for (final path in candidates) {
      final f = File(path);
      if (f.existsSync()) {
        try {
          return f.readAsStringSync();
        } catch (_) {}
      }
    }
    return null;
  }

  /// Detect license type from LICENSE file content using simple heuristics.
  String? _detectLicense(String? text) {
    if (text == null || text.isEmpty) return null;
    final upper = text.toUpperCase();

    // Order matters: more specific first
    if (upper.contains('GNU AFFERO GENERAL PUBLIC LICENSE') &&
        upper.contains('VERSION 3')) {
      return 'AGPL-3.0';
    }
    if (upper.contains('GNU GENERAL PUBLIC LICENSE') &&
        upper.contains('VERSION 3')) {
      return 'GPL-3.0';
    }
    if (upper.contains('GNU GENERAL PUBLIC LICENSE') &&
        upper.contains('VERSION 2')) {
      return 'GPL-2.0';
    }
    if (upper.contains('GNU LESSER GENERAL PUBLIC LICENSE') &&
        upper.contains('VERSION 3')) {
      return 'LGPL-3.0';
    }
    if (upper.contains('GNU LESSER GENERAL PUBLIC LICENSE') &&
        upper.contains('VERSION 2')) {
      return 'LGPL-2.1';
    }
    if (upper.contains('APACHE LICENSE') && upper.contains('VERSION 2')) {
      return 'Apache-2.0';
    }
    if (upper.contains('MIT LICENSE') || upper.contains('PERMISSION IS HEREBY GRANTED, FREE OF CHARGE')) {
      return 'MIT';
    }
    if (upper.contains('BSD 3-CLAUSE') ||
        (upper.contains('REDISTRIBUTION AND USE') &&
            upper.contains('NEITHER THE NAME'))) {
      return 'BSD-3-Clause';
    }
    if (upper.contains('BSD 2-CLAUSE') ||
        (upper.contains('REDISTRIBUTION AND USE') &&
            !upper.contains('NEITHER THE NAME') &&
            !upper.contains('MIT'))) {
      return 'BSD-2-Clause';
    }
    if (upper.contains('ISC LICENSE')) {
      return 'ISC';
    }
    if (upper.contains('THE UNLICENSE') || upper.contains('UNLICENSE')) {
      return 'Unlicense';
    }
    if (upper.contains('CC0') || upper.contains('CREATIVE COMMONS ZERO')) {
      return 'CC0-1.0';
    }
    if (upper.contains('MOZILLA PUBLIC LICENSE') && upper.contains('2.0')) {
      return 'MPL-2.0';
    }
    if (upper.contains('BOOST SOFTWARE LICENSE')) {
      return 'BSL-1.0';
    }

    return null;
  }
}
