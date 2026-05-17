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
    required this.signedWithDebugCert,
    required this.usesAddJavascriptInterface,
    required this.suspiciousStrings,
    required this.dexCount,
    required this.assetSecretsFound,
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
  final bool signedWithDebugCert;
  final bool usesAddJavascriptInterface;
  final List<String> suspiciousStrings;
  final int dexCount;
  final List<String> assetSecretsFound;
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
    var signedDebug = false;
    var usesJsBridge = false;
    var dexCount = 0;
    List<int>? manifestBytes;
    final suspicious = <String>{};
    final assetSecrets = <String>{};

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
      if (name.endsWith('.dex')) {
        dexCount++;
        final content = entry.content as List<int>;
        if (!usesJsBridge && _containsAscii(content, 'addJavascriptInterface')) {
          usesJsBridge = true;
        }
        final urls = _findInsecureUrls(content);
        suspicious.addAll(urls);
      }
      if (name.startsWith('META-INF/') &&
          (name.endsWith('.RSA') || name.endsWith('.DSA') || name.endsWith('.EC'))) {
        hasV1 = true;
        final content = entry.content as List<int>;
        if (_containsAscii(content, 'Android Debug')) {
          signedDebug = true;
        }
      }
      if (name.startsWith('assets/') ||
          name == 'res/raw/config.json' ||
          name.endsWith('.json') ||
          name.endsWith('.properties') ||
          name.endsWith('.txt')) {
        final content = entry.content as List<int>;
        if (content.length < 200000) {
          final secrets = _scanForSecrets(content);
          for (final s in secrets) {
            assetSecrets.add('$name: $s');
          }
        }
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
      signedWithDebugCert: signedDebug,
      usesAddJavascriptInterface: usesJsBridge,
      suspiciousStrings: (suspicious.toList()..sort()).take(20).toList(),
      dexCount: dexCount,
      assetSecretsFound: (assetSecrets.toList()..sort()).take(10).toList(),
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

  static bool _containsAscii(List<int> bytes, String needle) {
    final needleBytes = needle.codeUnits;
    final n = needleBytes.length;
    if (n == 0 || bytes.length < n) return false;
    outer:
    for (var i = 0; i <= bytes.length - n; i++) {
      for (var j = 0; j < n; j++) {
        if (bytes[i + j] != needleBytes[j]) continue outer;
      }
      return true;
    }
    return false;
  }

  static List<String> _findInsecureUrls(List<int> bytes) {
    final s = String.fromCharCodes(bytes.where((b) => b >= 0x20 && b < 0x7F));
    final re = RegExp(r'http://[a-zA-Z0-9.\-]+(?::\d+)?(/[\w.\-/?&=%]*)?');
    final out = <String>{};
    for (final m in re.allMatches(s)) {
      final url = m.group(0)!;
      if (url.contains('localhost') ||
          url.contains('127.0.0.1') ||
          url.contains('10.0.2.2') ||
          url.contains('w3.org') ||
          url.contains('schemas.android.com') ||
          url.contains('ns.adobe.com') ||
          url.contains('apache.org')) {
        continue;
      }
      out.add(url);
      if (out.length >= 20) break;
    }
    return out.toList();
  }

  static List<String> _scanForSecrets(List<int> bytes) {
    final s = String.fromCharCodes(bytes.where((b) => b >= 0x20 && b < 0x7F));
    final patterns = <({String name, RegExp re})>[
      (name: 'AWS access key', re: RegExp(r'AKIA[0-9A-Z]{16}')),
      (name: 'Google API key', re: RegExp(r'AIza[0-9A-Za-z_\-]{35}')),
      (name: 'GitHub PAT', re: RegExp(r'ghp_[0-9A-Za-z]{36}')),
      (name: 'Slack token', re: RegExp(r'xox[baprs]-[0-9A-Za-z\-]{10,}')),
      (name: 'JWT-like', re: RegExp(r'eyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}')),
      (name: 'PEM private key', re: RegExp(r'-----BEGIN (RSA|EC|PRIVATE|OPENSSH) PRIVATE KEY-----')),
    ];
    final out = <String>{};
    for (final p in patterns) {
      if (p.re.hasMatch(s)) out.add(p.name);
    }
    return out.toList();
  }
}
