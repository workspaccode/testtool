import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../scanners/base/subprocess_runner.dart';

class AdbDevice {
  const AdbDevice({required this.serial, required this.state});
  final String serial;
  final String state;
  bool get isOnline => state == 'device';
}

class AdbPackage {
  const AdbPackage({required this.packageName, required this.apkPaths});
  final String packageName;
  final List<String> apkPaths;
}

class AdbClient {
  AdbClient(this._runner);
  final SubprocessRunner _runner;

  Future<bool> isAvailable() => _runner.isAvailable('adb');

  Future<List<AdbDevice>> listDevices() async {
    final result = await _runner.run('adb', ['devices', '-l']);
    if (!result.ok) {
      throw AdbException('adb devices failed: ${result.stderr.trim()}');
    }
    final devices = <AdbDevice>[];
    final lines = result.stdout.trim().split('\n');
    for (final line in lines.skip(1)) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final parts = trimmed.split(RegExp(r'\s+'));
      if (parts.length >= 2) {
        final serial = parts[0];
        final state = parts[1];
        if (serial != '') {
          devices.add(AdbDevice(serial: serial, state: state));
        }
      }
    }
    return devices;
  }

  Future<List<String>> listPackages(String serial) async {
    final result = await _runner.run('adb', ['-s', serial, 'shell', 'pm', 'list', 'packages']);
    if (!result.ok) {
      throw AdbException('pm list packages failed: ${result.stderr.trim()}');
    }
    final packages = <String>[];
    for (final line in result.stdout.trim().split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('package:')) {
        packages.add(trimmed.substring('package:'.length));
      }
    }
    return packages;
  }

  Future<List<String>> getApkPaths(String serial, String packageName) async {
    final result = await _runner.run('adb', ['-s', serial, 'shell', 'pm', 'path', packageName]);
    if (!result.ok) {
      throw AdbException('pm path $packageName failed: ${result.stderr.trim()}');
    }
    final paths = <String>[];
    for (final line in result.stdout.trim().split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('package:')) {
        paths.add(trimmed.substring('package:'.length));
      }
    }
    if (paths.isEmpty) {
      throw AdbException('No APK paths found for $packageName');
    }
    return paths;
  }

  Future<String> pullApk(String serial, String remotePath, String localDir) async {
    final localPath = p.join(localDir, p.basename(remotePath));
    final result = await _runner.run('adb', ['-s', serial, 'pull', remotePath, localPath]);
    if (!result.ok) {
      throw AdbException('pull $remotePath failed: ${result.stderr.trim()}');
    }
    if (!File(localPath).existsSync()) {
      throw AdbException('Pulled file not found at $localPath');
    }
    return localPath;
  }

  Future<String> pullApkToTemp(String serial, String packageName) async {
    final remotePaths = await getApkPaths(serial, packageName);
    final baseApk = remotePaths.firstWhere(
      (p) => p.endsWith('.apk'),
      orElse: () => remotePaths.first,
    );
    final tempDir = await _getTempDir();
    return pullApk(serial, baseApk, tempDir);
  }

  Future<bool> isFlutterApp(String serial, String packageName) async {
    try {
      final result = await _runner.run(
        'adb',
        ['-s', serial, 'shell', 'ls', '/data/app/**/$packageName-*/lib/'],
        timeout: const Duration(seconds: 10),
      );
      if (result.ok && result.stdout.contains('libflutter.so')) {
        return true;
      }
    } catch (_) {}
    final apkPath = await pullApkToTemp(serial, packageName);
    try {
      final zipResult = await _runner.run(
        'powershell',
        ['-NoProfile', '-Command', 'Add-Type -A System.IO.Compression.FileSystem; [System.IO.Compression.ZipFile]::OpenRead("$apkPath").Entries | Where-Object { \$_.FullName -like "*/libflutter.so" } | Select-Object -First 1 | ForEach-Object { \$_.FullName }'],
        timeout: const Duration(seconds: 15),
      );
      return zipResult.stdout.trim().isNotEmpty;
    } finally {
      try {
        File(apkPath).deleteSync();
      } catch (_) {}
    }
  }

  Future<String> getDeviceInfo(String serial) async {
    final props = ['ro.product.brand', 'ro.product.model', 'ro.build.version.release', 'ro.build.version.sdk'];
    final info = <String, String>{};
    for (final prop in props) {
      final result = await _runner.run('adb', ['-s', serial, 'shell', 'getprop', prop]);
      if (result.ok) {
        info[prop] = result.stdout.trim();
      }
    }
    return '${info['ro.product.brand'] ?? '?'} ${info['ro.product.model'] ?? '?'} · Android ${info['ro.build.version.release'] ?? '?'} (API ${info['ro.build.version.sdk'] ?? '?'})';
  }

  Future<String> _getTempDir() async {
    final temp = await getTemporaryDirectory();
    final vibeyardTemp = Directory(p.join(temp.path, 'vibeyard', 'adb_pull'));
    await vibeyardTemp.create(recursive: true);
    return vibeyardTemp.path;
  }
}

class AdbException implements Exception {
  const AdbException(this.message);
  final String message;
  @override
  String toString() => 'AdbException: $message';
}
