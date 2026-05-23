import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rule_base.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/command_injection.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/path_traversal.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/sql_injection.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/trust_all_certs.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/weak_crypto.dart';

({CompilationUnit unit, LineInfo li, String src}) _parse(String src) {
  final r = parseString(content: src, throwIfDiagnostics: false);
  return (unit: r.unit, li: LineInfo.fromSource(src), src: src);
}

void main() {
  group('SqlInjectionRule', () {
    test('flags rawQuery with interpolation', () {
      const src = "void m(db, id) { db.rawQuery('SELECT * FROM t WHERE id = \$id'); }";
      final p = _parse(src);
      final sink = RuleSink();
      SqlInjectionRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('ignores parameterized query', () {
      const src = "void m(db, id) { db.rawQuery('SELECT * FROM t WHERE id = ?', [id]); }";
      final p = _parse(src);
      final sink = RuleSink();
      SqlInjectionRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('CommandInjectionRule', () {
    test('flags Process.run with runInShell:true', () {
      const src = "void m(x) { Process.run('cmd', [], runInShell: true); }";
      final p = _parse(src);
      final sink = RuleSink();
      CommandInjectionRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('flags Process.run with interpolated first arg', () {
      const src = "void m(x) { Process.run('ls \$x', []); }";
      final p = _parse(src);
      final sink = RuleSink();
      CommandInjectionRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('ignores Process.run with literal argv', () {
      const src = "void m() { Process.run('ls', ['-l']); }";
      final p = _parse(src);
      final sink = RuleSink();
      CommandInjectionRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('PathTraversalRule', () {
    test('flags File with interpolated path', () {
      const src = "void m(name) { final f = File('/data/\$name'); }";
      final p = _parse(src);
      final sink = RuleSink();
      PathTraversalRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('ignores File with literal path', () {
      const src = "void m() { final f = File('/data/static.txt'); }";
      final p = _parse(src);
      final sink = RuleSink();
      PathTraversalRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('WeakCryptoRule', () {
    test('flags MD5 algorithm string', () {
      const src = "void m() { Crypto.getInstance('MD5'); }";
      final p = _parse(src);
      final sink = RuleSink();
      WeakCryptoRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, greaterThanOrEqualTo(1));
    });

    test('flags AES/ECB string', () {
      const src = "void m() { Cipher.getInstance('AES/ECB/PKCS5Padding'); }";
      final p = _parse(src);
      final sink = RuleSink();
      WeakCryptoRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, greaterThanOrEqualTo(1));
    });

    test('ignores SHA-256', () {
      const src = "void m() { Crypto.getInstance('SHA-256'); }";
      final p = _parse(src);
      final sink = RuleSink();
      WeakCryptoRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('TrustAllCertsRule', () {
    test('flags badCertificateCallback returning true', () {
      const src = '''
void m(client) {
  client.badCertificateCallback = (cert, host, port) => true;
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      TrustAllCertsRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('does not flag callback that returns false', () {
      const src = '''
void m(client) {
  client.badCertificateCallback = (cert, host, port) => false;
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      TrustAllCertsRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });
}
