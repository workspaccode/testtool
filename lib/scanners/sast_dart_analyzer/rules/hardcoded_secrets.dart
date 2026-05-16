import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class HardcodedSecretsRule extends DartLintRule {
  @override
  String get id => 'VBY-SEC-001';
  @override
  String get title => 'Hardcoded secret detected';
  @override
  Severity get severity => Severity.high;
  @override
  String get description =>
      'String literal looks like an API key, token, or password. Hardcoded secrets in source code leak via decompiled APKs, Git history, and crash logs.';
  @override
  String? get remediation =>
      'Move secret to environment variable, secure storage (flutter_secure_storage), or a backend-issued token. Rotate the leaked credential.';
  @override
  String? get cweId => 'CWE-798';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/798.html',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m1-improper-credential-usage',
      ];

  static final _patterns = <({String name, RegExp re})>[
    (name: 'AWS access key', re: RegExp(r'AKIA[0-9A-Z]{16}')),
    (name: 'Google API key', re: RegExp(r'AIza[0-9A-Za-z_\-]{35}')),
    (name: 'GitHub personal access token', re: RegExp(r'ghp_[0-9A-Za-z]{36}')),
    (name: 'Slack token', re: RegExp(r'xox[baprs]-[0-9A-Za-z\-]{10,}')),
    (name: 'Stripe live key', re: RegExp(r'sk_live_[0-9A-Za-z]{20,}')),
    (name: 'Generic private key block', re: RegExp(r'-----BEGIN (RSA|EC|PRIVATE|OPENSSH) PRIVATE KEY-----')),
    (name: 'JWT-like token', re: RegExp(r'eyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}')),
  ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_SecretsVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _SecretsVisitor extends RecursiveAstVisitor<void> {
  _SecretsVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final HardcodedSecretsRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    _check(node.value, node.offset, node.end);
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitAdjacentStrings(AdjacentStrings node) {
    final s = node.strings.whereType<SimpleStringLiteral>().map((e) => e.value).join();
    _check(s, node.offset, node.end);
    super.visitAdjacentStrings(node);
  }

  void _check(String value, int offset, int end) {
    if (value.length < 16) return;
    for (final p in HardcodedSecretsRule._patterns) {
      if (p.re.hasMatch(value)) {
        final start = lineInfo.locate(offset);
        final last = lineInfo.locate(end);
        sink.emit(RuleFinding(
          ruleId: rule.id,
          title: '${rule.title} (${p.name})',
          description: rule.description,
          severity: rule.severity,
          filePath: filePath,
          startLine: start.line,
          startColumn: start.column,
          endLine: last.line,
          endColumn: last.column,
          snippet: lineInfo.snippet(source, offset, end),
          remediation: rule.remediation,
          cweId: rule.cweId,
          references: rule.references,
        ));
        return;
      }
    }
  }
}
