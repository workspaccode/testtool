import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class InsecureHttpRule extends DartLintRule {
  @override
  String get id => 'VBY-NET-001';
  @override
  String get title => 'Insecure HTTP URL';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'String literal contains an http:// URL. Traffic is unencrypted and vulnerable to MITM attacks.';
  @override
  String? get remediation => 'Use https://. If targeting a development server, isolate via build flavors.';
  @override
  String? get cweId => 'CWE-319';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/319.html',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m5-insecure-communication',
      ];

  static final _re = RegExp(r'http://(?!(localhost|127\.0\.0\.1|10\.0\.2\.2|0\.0\.0\.0))');

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_HttpVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _HttpVisitor extends RecursiveAstVisitor<void> {
  _HttpVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final InsecureHttpRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    final v = node.value;
    if (InsecureHttpRule._re.hasMatch(v)) {
      final start = lineInfo.locate(node.offset);
      final end = lineInfo.locate(node.end);
      sink.emit(RuleFinding(
        ruleId: rule.id,
        title: rule.title,
        description: rule.description,
        severity: rule.severity,
        filePath: filePath,
        startLine: start.line,
        startColumn: start.column,
        endLine: end.line,
        endColumn: end.column,
        snippet: lineInfo.snippet(source, node.offset, node.end),
        remediation: rule.remediation,
        cweId: rule.cweId,
        references: rule.references,
      ));
    }
    super.visitSimpleStringLiteral(node);
  }
}
