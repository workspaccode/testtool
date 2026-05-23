import 'dart:io';

import 'package:path/path.dart' as p;

import '../base/subprocess_runner.dart';

class DecodedManifest {
  const DecodedManifest({required this.xml, required this.usedTool});
  final String xml;
  final String usedTool;
}

class AaptDecoder {
  AaptDecoder(this._runner);
  final SubprocessRunner _runner;

  Future<bool> isAaptAvailable() async {
    return await _runner.isAvailable('aapt2') || await _runner.isAvailable('aapt');
  }

  Future<bool> isApktoolAvailable() async => _runner.isAvailable('apktool');

  Future<DecodedManifest?> decode(String apkPath) async {
    if (await _runner.isAvailable('aapt2')) {
      final res = await _runner.run(
        'aapt2',
        ['dump', 'xmltree', '--file', 'AndroidManifest.xml', apkPath],
        timeout: const Duration(seconds: 60),
      );
      if (res.ok) return DecodedManifest(xml: res.stdout, usedTool: 'aapt2');
    }
    if (await _runner.isAvailable('aapt')) {
      final res = await _runner.run(
        'aapt',
        ['dump', 'xmltree', apkPath, 'AndroidManifest.xml'],
        timeout: const Duration(seconds: 60),
      );
      if (res.ok) return DecodedManifest(xml: res.stdout, usedTool: 'aapt');
    }
    if (await _runner.isAvailable('apktool')) {
      final tmp = await Directory.systemTemp.createTemp('secureapps_apk_');
      try {
        final outDir = p.join(tmp.path, 'out');
        final res = await _runner.run(
          'apktool',
          ['d', '-f', '-q', '-s', '-o', outDir, apkPath],
          timeout: const Duration(minutes: 3),
        );
        if (res.ok) {
          final manifest = File(p.join(outDir, 'AndroidManifest.xml'));
          if (await manifest.exists()) {
            final xml = await manifest.readAsString();
            return DecodedManifest(xml: xml, usedTool: 'apktool');
          }
        }
      } finally {
        await tmp.delete(recursive: true).catchError((_) => tmp);
      }
    }
    return null;
  }
}

