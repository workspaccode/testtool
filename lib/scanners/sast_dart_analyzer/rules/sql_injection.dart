import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class SqlInjectionRule extends DartLintRule {
  @override
  String get id => 'VBY-SQL-001';
  @override
  String get title => 'Possible SQL injection — interpolated query string';
  @override
  Severity get severity => Severity.high;
  @override
  String get description =>
      'rawQuery / execute / execSQL called with an interpolated string. User-controlled values concatenated into SQL allow injection.';
  @override
  String? get remediation =>
      'Use parameterized queries: rawQuery("SELECT * FROM t WHERE id = ?", [userId]).';
  @override
  String? get cweId => 'CWE-89';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/89.html',
        'https://owasp.org/Top10/A03_2021-Injection/',
      ];

  static const _sqlMethods = {
    'rawQuery',
    'rawDelete',
    'rawInsert',
    'rawUpdate',
    'execute',
    'executeSql',
    'execSQL',
    'query',
  };

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_SqlVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _SqlVisitor extends RecursiveAstVisitor<void> {
  _SqlVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final SqlInjectionRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (SqlInjectionRule._sqlMethods.contains(node.methodName.name)) {
      final first = node.argumentList.arguments.firstOrNull;
      if (first != null && _isInterpolated(first)) {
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
    }
    super.visitMethodInvocation(node);
  }

  bool _isInterpolated(Expression e) {
    if (e is StringInterpolation) return true;
    if (e is BinaryExpression && e.operator.lexeme == '+') return true;
    return false;
  }
}
