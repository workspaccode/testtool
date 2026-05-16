import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

class ApkSummary {
  const ApkSummary({
    required this.path,
    required this.sizeBytes,
    required this.sha256Hex,
    required this.entryCount,
    required this.abis,
    required this.isFlutterApp,
    required this.hasV1Signature,
    required this.hasV2OrV3Signature,
    required this.manifestBytes,
    required this.permissions,
  });

  final String path;
  final int sizeBytes;
  final String sha256Hex;
  final int entryCount;
  final List<String> abis;
  final bool isFlutterApp;
  final bool hasV1Signature;
  final bool hasV2OrV3Signature;
  final List<int>? manifestBytes;
  final List<String> permissions;
}

class ApkInspector {
  static Future<ApkSummary> inspect(String path) async {
    final file = File(path);
    final bytes = await file.readAsBytes();
    final digest = sha256.convert(bytes);

    final archive = ZipDecoder().decodeBytes(bytes, verify: false);

    final abis = <String>{};
    var isFlutter = false;
    var hasV1 = false;
    List<int>? manifestBytes;

    for (final entry in archive.files) {
      final name = entry.name;
      if (name.startsWith('lib/')) {
        final parts = name.split('/');
        if (parts.length >= 3) {
          abis.add(parts[1]);
          if (parts[2] == 'libflutter.so') isFlutter = true;
        }
      }
      if (name == 'AndroidManifest.xml') {
        manifestBytes = entry.content as List<int>;
      }
      if (name.startsWith('META-INF/') &&
          (name.endsWith('.RSA') || name.endsWith('.DSA') || name.endsWith('.EC'))) {
        hasV1 = true;
      }
    }

    final hasV2OrV3 = _hasApkSigningBlock(bytes);
    final permissions = _extractPermissionStrings(manifestBytes);

    return ApkSummary(
      path: path,
      sizeBytes: bytes.length,
      sha256Hex: digest.toString(),
      entryCount: archive.files.length,
      abis: abis.toList()..sort(),
      isFlutterApp: isFlutter,
      hasV1Signature: hasV1,
      hasV2OrV3Signature: hasV2OrV3,
      manifestBytes: manifestBytes,
      permissions: permissions,
    );
  }

  static bool _hasApkSigningBlock(List<int> bytes) {
    if (bytes.length < 24) return false;
    const magicLo = 0x20323142; // "B2 "
    const magicHi = 0x20676953; // "Sig "
    for (var off = bytes.length - 24; off > 0 && off > bytes.length - 65536; off--) {
      final lo = bytes[off] |
          (bytes[off + 1] << 8) |
          (bytes[off + 2] << 16) |
          (bytes[off + 3] << 24);
      final hi = bytes[off + 4] |
          (bytes[off + 5] << 8) |
          (bytes[off + 6] << 16) |
          (bytes[off + 7] << 24);
      if (lo == magicLo && hi == magicHi) return true;
    }
    return false;
  }

  static List<String> _extractPermissionStrings(List<int>? manifestBytes) {
    if (manifestBytes == null) return const [];
    final out = <String>{};
    final s = String.fromCharCodes(
      manifestBytes.where((b) => b >= 0x20 && b < 0x7F),
    );
    final re = RegExp(r'android\.permission\.[A-Z_]+');
    for (final m in re.allMatches(s)) {
      out.add(m.group(0)!);
    }
    return out.toList()..sort();
  }
}
