import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:path/path.dart' as p;

import '../../data/adb/adb_client.dart';
import '../../domain/models/scan_result.dart';
import '../../domain/models/scan_target.dart';
import '../../domain/models/scanner_capability.dart';
import '../../domain/models/vulnerability.dart';
import '../../domain/ports/scanner.dart';
import '../base/subprocess_runner.dart';
import '../mast_apktool/apktool_scanner.dart';
import '../mast_mobsf/mobsf_scanner.dart';

class LiveDeviceScanner implements Scanner {
  LiveDeviceScanner(AdbClient adbClient, SubprocessRunner runner, {MobsfScanner? mobsf})
      : _adb = adbClient,
        _mobsf = mobsf ?? MobsfScanner(),
        _apktool = ApktoolScanner(runner);

  final AdbClient _adb;
  final MobsfScanner _mobsf;
  final ApktoolScanner _apktool;
  static const _name = 'live_device';

  @override
  ScannerCapability get capability => const ScannerCapability(
        name: _name,
        displayName: 'Live Device — ADB APK pull + MAST pipeline',
        category: ScanCategory.mast,
        supportedTargets: {TargetKind.liveDevice},
        requiredBinaries: ['adb'],
        estimatedDuration: Duration(minutes: 2),
      );

  @override
  Future<AvailabilityCheck> checkAvailability() async {
    final available = await _adb.isAvailable();
    if (!available) {
      return const AvailabilityCheck(
        available: false,
        message: 'adb not found. Install via "winget install Google.PlatformTools" and ensure it is on PATH.',
      );
    }
    try {
      final devices = await _adb.listDevices();
      if (devices.isEmpty) {
        return const AvailabilityCheck(
          available: false,
          message: 'adb is available but no devices are connected. Attach an Android device via USB and enable USB debugging.',
        );
      }
      return const AvailabilityCheck(available: true);
    } catch (e) {
      return AvailabilityCheck(available: false, message: 'adb error: $e');
    }
  }

  @override
  bool canHandle(ScanTarget target) => capability.supportedTargets.contains(target.kind);

  @override
  Stream<ScanEvent> scan(ScanContext ctx) async* {
    final started = DateTime.now();
    final target = ctx.target as LiveDeviceTarget;
    String? pulledApkPath;

    try {
      yield ScanProgress(0.05, phase: 'Verifying device connection');
      final devices = await _adb.listDevices();
      final device = devices.where((d) => d.serial == target.adbSerial).firstOrNull;
      if (device == null) {
        throw AdbException('Device ${target.adbSerial} not found. Run "adb devices" to list connected devices.');
      }
      if (!device.isOnline) {
        throw AdbException('Device ${target.adbSerial} is in state "${device.state}", not "device".');
      }

      final deviceInfo = await _adb.getDeviceInfo(target.adbSerial);
      yield ScanLog('Connected: $deviceInfo (serial: ${target.adbSerial})');

      yield ScanProgress(0.15, phase: 'Verifying package exists');
      final packages = await _adb.listPackages(target.adbSerial);
      if (!packages.contains(target.packageName)) {
        throw AdbException('Package ${target.packageName} not installed on device ${target.adbSerial}.');
      }
      yield ScanLog('Found package: ${target.packageName}');

      final isFlutter = await _adb.isFlutterApp(target.adbSerial, target.packageName);
      yield ScanLog('Flutter app: ${isFlutter ? "yes" : "no"}');

      yield ScanProgress(0.25, phase: 'Pulling APK from device');
      pulledApkPath = await _adb.pullApkToTemp(target.adbSerial, target.packageName);
      final apkFile = File(pulledApkPath);
      final apkSize = apkFile.lengthSync();
      yield ScanLog('Pulled APK: ${p.basename(pulledApkPath)} (${(apkSize / 1024 / 1024).toStringAsFixed(1)} MB)');

      final apkBytes = await apkFile.readAsBytes();
      final apkHash = crypto.sha256.convert(apkBytes).toString();
      yield ScanLog('APK SHA256: $apkHash');

      final apkTarget = ApkFileTarget(
        id: target.id,
        created: target.created,
        absolutePath: pulledApkPath,
        sha256: apkHash,
      );

      final apkCtx = ScanContext(target: apkTarget, workDir: pulledApkPath);

      yield ScanProgress(0.40, phase: 'Running MAST — APK metadata');
      yield* _runSubScanner(_apktool, apkCtx, started);

      yield ScanProgress(0.70, phase: 'Running MAST — MobSF');
      yield* _runSubScanner(_mobsf, apkCtx, started);

      yield ScanProgress(1.0, phase: 'Done');
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.success,
        duration: DateTime.now().difference(started),
        findingsCount: 0,
      ));
    } catch (e, st) {
      yield ScanFailed(e, st);
      yield ScanCompleted(ScannerOutcome(
        scannerName: _name,
        status: ScannerStatus.failed,
        duration: DateTime.now().difference(started),
        errorMessage: e.toString(),
      ));
    } finally {
      if (pulledApkPath != null) {
        try {
          File(pulledApkPath).deleteSync();
        } catch (_) {}
      }
    }
  }

  Stream<ScanEvent> _runSubScanner(Scanner scanner, ScanContext apkCtx, DateTime scanStarted) async* {
    final avail = await scanner.checkAvailability();
    if (!avail.available) {
      yield ScanLog('${scanner.capability.name} skipped: ${avail.message}', level: LogLevel.warn);
      return;
    }

    try {
      await for (final ev in scanner.scan(apkCtx)) {
        switch (ev) {
          case ScanFinding():
            yield ev;
          case ScanLog():
            yield ScanLog('[${scanner.capability.name}] ${ev.line}', level: ev.level);
          case ScanProgress():
            yield ev;
          case ScanCompleted():
            yield ScanLog('${scanner.capability.name} completed: ${ev.outcome.findingsCount} findings', level: LogLevel.info);
          case ScannerUnavailable():
            yield ScanLog('${scanner.capability.name} unavailable: ${ev.message}', level: LogLevel.warn);
          case ScanFailed():
            yield ScanLog('${scanner.capability.name} failed: ${ev.error}', level: LogLevel.error);
        }
      }
    } catch (e) {
      yield ScanLog('${scanner.capability.name} threw: $e', level: LogLevel.error);
    }
  }
}
