import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rule_base.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/hardcoded_secrets.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/insecure_http.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/insecure_random.dart';
import 'package:secureapps/scanners/sast_dart_analyzer/rules/webview_javascript.dart';

({CompilationUnit unit, LineInfo li, String src}) _parse(String src) {
  final r = parseString(content: src, throwIfDiagnostics: false);
  return (unit: r.unit, li: LineInfo.fromSource(src), src: src);
}

void main() {
  group('HardcodedSecretsRule', () {
    test('detects AWS access key', () {
      const src = "const k = 'AKIAIOSFODNN7EXAMPLE';";
      final p = _parse(src);
      final sink = RuleSink();
      HardcodedSecretsRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
      expect(sink.findings.first.title, contains('AWS'));
    });

    test('detects Stripe live key', () {
      // Build literal at runtime so source file never holds a full
      // sk_live_ value that secret-scanners would block.
      final body = 'REDACTEDTESTKEY${'A' * 20}';
      final src = "const k = 'sk_live_$body';";
      final p = _parse(src);
      final sink = RuleSink();
      HardcodedSecretsRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('ignores short strings', () {
      const src = "const k = 'short';";
      final p = _parse(src);
      final sink = RuleSink();
      HardcodedSecretsRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('InsecureHttpRule', () {
    test('flags http:// remote URL', () {
      const src = "const u = 'http://api.example.com/x';";
      final p = _parse(src);
      final sink = RuleSink();
      InsecureHttpRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('ignores http://localhost', () {
      const src = "const u = 'http://localhost:8080';";
      final p = _parse(src);
      final sink = RuleSink();
      InsecureHttpRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });

    test('ignores https://', () {
      const src = "const u = 'https://api.example.com';";
      final p = _parse(src);
      final sink = RuleSink();
      InsecureHttpRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('WebViewJavaScriptRule', () {
    test('flags setJavaScriptMode(JavaScriptMode.unrestricted)', () {
      const src = '''
class W {
  void m() { setJavaScriptMode(JavaScriptMode.unrestricted); }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      WebViewJavaScriptRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('does not flag disabled mode', () {
      const src = '''
class W {
  void m() { setJavaScriptMode(JavaScriptMode.disabled); }
}
''';
      final p = _parse(src);
      final sink = RuleSink();
      WebViewJavaScriptRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });

  group('InsecureRandomRule', () {
    test('flags Random()', () {
      const src = "import 'dart:math'; final r = Random();";
      final p = _parse(src);
      final sink = RuleSink();
      InsecureRandomRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings.length, 1);
    });

    test('does not flag Random.secure()', () {
      const src = "import 'dart:math'; final r = Random.secure();";
      final p = _parse(src);
      final sink = RuleSink();
      InsecureRandomRule().check(p.unit, p.li, 'a.dart', src, sink);
      expect(sink.findings, isEmpty);
    });
  });
}
