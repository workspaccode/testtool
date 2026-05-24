import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:version/version.dart';

import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/severity.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';

class HostAuditScanner implements Scanner {
  static const _name = 'host_audit';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'Host Machine Audit',
        category: ScanCategory.host,
        supportedTargets: {TargetKind.sourceDir},
        requiredBinaries: [],
        networkRequired: false,
        estimatedDuration: Duration(seconds: 15),
      );

  @override
  Future<AvailabilityCheck> checkAvailability() async =>
      const AvailabilityCheck(available: true);

  @override
  bool canHandle(ScanTarget target) =>
      capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    yield ScanProgress(0.0, phase: 'Host Audit');
    yield const ScanLog('Starting host machine audit...');

    yield ScanProgress(0.2, phase: 'Checking Flutter & Dart SDK');
    yield* _checkFlutterSdk();

    yield ScanProgress(0.5, phase: 'Checking dev tools');
    yield* _checkDevTools();

    yield ScanProgress(0.7, phase: 'Checking ADB');
    yield* _checkAdbWifi();

    yield ScanProgress(0.85, phase: 'Checking environment');
    yield* _checkEnvLeaks();

    yield ScanProgress(1.0, phase: 'Done');
    yield ScanCompleted(ScannerOutcome(
      scannerName: _name,
      status: ScannerStatus.success,
      duration: Duration.zero,
    ));
  }

  /// Fetches Flutter + Dart version + channel from a single `flutter --version --machine` call.
  Stream<ScanEvent> _checkFlutterSdk() async* {
    final jsonStr = await _safeRun('flutter', ['--version', '--machine']);
    if (jsonStr == null) {
      yield const ScanLog('Flutter/Dart SDK not found — skip checks',
          level: LogLevel.warn);
      return;
    }

    Map<String, dynamic> json;
    try {
      json = jsonDecode(jsonStr) as Map<String, dynamic>;
    } catch (_) {
      yield const ScanLog('Failed to parse flutter --machine output',
          level: LogLevel.warn);
      return;
    }

    // ── Dart SDK version from the same JSON ──
    final dartVer = json['dartSdkVersion'] as String?;
    if (dartVer != null) {
      final installed = _parseVersion(dartVer);
      final latest = await _fetchLatestVersion('dart', 'dart-lang/sdk');
      if (installed != null && latest != null) {
        if (installed < latest) {
          yield ScanFinding(Vulnerability(
            id: 'HOST-DART-001::$dartVer',
            ruleId: 'HOST-DART-001',
            severity: Severity.medium,
            category: ScanCategory.host,
            scannerName: _name,
            title: 'Outdated Dart SDK',
            description:
                'Dart $dartVer installed — latest stable is $latest',
            remediation: 'Run: dart upgrade',
            detectedAt: DateTime.now(),
          ));
        } else {
          yield ScanLog('Dart SDK $dartVer — up to date');
        }
      } else {
        yield ScanLog('Dart SDK $dartVer — could not check latest',
            level: LogLevel.warn);
      }
    }

    // ── Flutter channel ──
    final channel = json['channel'] as String?;
    if (channel != null && channel != 'stable') {
      yield ScanFinding(Vulnerability(
        id: 'HOST-FL-002::$channel',
        ruleId: 'HOST-FL-002',
        severity: Severity.low,
        category: ScanCategory.host,
        scannerName: _name,
        title: 'Non-stable Flutter channel',
        description:
            'Currently on "$channel" channel — may have unstable engine',
        remediation: 'Run: flutter channel stable',
        detectedAt: DateTime.now(),
      ));
    } else if (channel != null) {
      yield ScanLog('Flutter channel: stable');
    }

    // ── Flutter SDK version ──
    final flutterVer = json['flutterVersion'] as String?;
    if (flutterVer == null) return;

    final installed = _parseVersion(flutterVer);
    if (installed == null) return;

    final latest = await _fetchLatestVersion('flutter', 'flutter/flutter');
    if (latest == null) {
      yield ScanLog('Flutter SDK $flutterVer — could not check latest',
          level: LogLevel.warn);
      return;
    }

    if (installed < latest) {
      yield ScanFinding(Vulnerability(
        id: 'HOST-FL-001::$flutterVer',
        ruleId: 'HOST-FL-001',
        severity: Severity.high,
        category: ScanCategory.host,
        scannerName: _name,
        title: 'Outdated Flutter SDK',
        description:
            'Flutter $flutterVer installed — latest stable is $latest',
        remediation: 'Run: flutter upgrade',
        detectedAt: DateTime.now(),
      ));
    } else {
      yield ScanLog('Flutter SDK $flutterVer — up to date');
    }
  }

  Stream<ScanEvent> _checkDevTools() async* {
    final gitVer = await _safeRun('git', ['--version']);
    if (gitVer != null) {
      yield ScanLog('Git: ${gitVer.trim()}');
    }
  }

  Stream<ScanEvent> _checkAdbWifi() async* {
    final output = await _safeRun('adb', ['devices']);
    if (output == null) return;

    final wifiDevices = output
        .split('\n')
        .where((line) => RegExp(r'\d+\.\d+\.\d+\.\d+:\d+').hasMatch(line))
        .toList();

    if (wifiDevices.isNotEmpty) {
      yield ScanFinding(Vulnerability(
        id: 'HOST-ADB-001::${wifiDevices.length}',
        ruleId: 'HOST-ADB-001',
        severity: Severity.medium,
        category: ScanCategory.host,
        scannerName: _name,
        title: 'ADB over WiFi is active',
        description:
            '${wifiDevices.length} device(s) connected over WiFi — risk on public networks',
        remediation:
            'Use USB connection instead, or ensure you are on a trusted network',
        detectedAt: DateTime.now(),
      ));
    }
  }

  Stream<ScanEvent> _checkEnvLeaks() async* {
    final leakyKeys = <String>[];

    const sensitivePatterns = [
      'API_KEY',
      'APIKEY',
      'APPSECRET',
      'SECRET',
      'TOKEN',
      'PASSWORD',
      'PASSWD',
      'AUTH',
      'CREDENTIAL',
    ];

    for (final entry in Platform.environment.entries) {
      final key = entry.key.toUpperCase();
      if (sensitivePatterns.any((p) => key.contains(p))) {
        leakyKeys.add(entry.key);
      }
    }

    if (leakyKeys.isNotEmpty) {
      yield ScanFinding(Vulnerability(
        id: 'HOST-ENV-001::${leakyKeys.length}',
        ruleId: 'HOST-ENV-001',
        severity: Severity.info,
        category: ScanCategory.host,
        scannerName: _name,
        title: 'Sensitive environment variables detected',
        description:
            'Found ${leakyKeys.length} env var(s) with sensitive names: ${leakyKeys.join(', ')}',
        remediation:
            'Review if these are needed, or use .env files with proper permissions',
        detectedAt: DateTime.now(),
      ));
    }
  }

  // ── Helpers ──

  Future<String?> _safeRun(String executable, List<String> args) async {
    try {
      final result = await Process.run(executable, args);
      if (result.exitCode != 0) return null;
      return result.stdout as String?;
    } on ProcessException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Version? _parseVersion(String v) {
    final match = RegExp(r'(\d+\.\d+\.\d+)').firstMatch(v);
    if (match == null) return null;
    try {
      return Version.parse(match.group(1)!);
    } catch (_) {
      return null;
    }
  }

  Future<Version?> _fetchLatestVersion(String name, String repo) async {
    try {
      final uri = Uri.parse(
          'https://api.github.com/repos/$repo/releases/latest');
      final response = await http
          .get(uri, headers: {'Accept': 'application/vnd.github.v3+json'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final tag = json['tag_name'] as String? ?? '';
      return _parseVersion(tag);
    } catch (_) {
      return null;
    }
  }
}
