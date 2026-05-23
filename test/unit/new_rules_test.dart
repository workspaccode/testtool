import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rule_base.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/backend_url_security.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/bluetooth_security.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/insecure_storage.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/missing_cert_pinning.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/wifi_security.dart';

({CompilationUnit unit, LineInfo li, String src}) _parse(String src) {
  final r = parseString(content: src, throwIfDiagnostics: false);
  return (unit: r.unit, li: LineInfo.fromSource(src), src: src);
}

void main() {
  group('InsecureStorageRule', () {
    test('flags SharedPreferences setString with secret-like key', () {
      const src = '''
void f() {
  prefs.setString("access_token", "abc");
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      InsecureStorageRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
      expect(sink.findings.first.title, contains('access_token'));
    });

    test('does not flag SharedPreferences setString with normal key', () {
      const src = "void f() { prefs.setString(\"theme_mode\", \"dark\"); }";
      final p = _parse(src);
      final sink = RuleSink();
      InsecureStorageRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('MissingCertPinningRule', () {
    test('flags bare new Dio()', () {
      const src = "void f() { final c = Dio(); c.get('https://x'); }";
      final p = _parse(src);
      final sink = RuleSink();
      MissingCertPinningRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('suppresses when CertificatePinning is present in file', () {
      const src = '''
import 'package:dio_certificate_pinning/dio_certificate_pinning.dart';
void f() {
  final c = Dio();
  c.interceptors.add(CertificatePinningInterceptor(allowedSHAFingerprints: ['â€¦']));
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      MissingCertPinningRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('BluetoothSecurityRule', () {
    test('flags connect() without bond verification', () {
      const src = '''
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
void f(BluetoothDevice d) async { await d.connect(); }
''';
      final p = _parse(src);
      final sink = RuleSink();
      BluetoothSecurityRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.any((f) => f.ruleId == 'VBY-BT-001'), true);
    });

    test('suppresses when bondState mentioned in same file', () {
      const src = '''
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
void f(BluetoothDevice d) async {
  if (d.bondState == BondState.bonded) {
    await d.connect();
  }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      BluetoothSecurityRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.where((f) => f.description.contains('connect()')), isEmpty);
    });
  });

  group('WifiSecurityRule', () {
    test('flags hardcoded WiFi password literal', () {
      const src = "void f() { final wifiPassword = 'MyHomeNetwork123'; }";
      final p = _parse(src);
      final sink = RuleSink();
      WifiSecurityRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('flags Socket.connect â†’ suggest SecureSocket', () {
      const src = "void f() { Socket.connect('host', 80); }";
      final p = _parse(src);
      final sink = RuleSink();
      WifiSecurityRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });
  });

  group('BackendUrlSecurityRule', () {
    test('flags string with api_key= in URL', () {
      const src = "const u = 'https://api.example.com/v1/get?api_key=abc123';";
      final p = _parse(src);
      final sink = RuleSink();
      BackendUrlSecurityRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('does not flag URL without secret query param', () {
      const src = "const u = 'https://api.example.com/v1/get?page=1';";
      final p = _parse(src);
      final sink = RuleSink();
      BackendUrlSecurityRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });
}
