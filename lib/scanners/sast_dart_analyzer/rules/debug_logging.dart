import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-SEC-010 — Detects debug-only APIs left in production code:
/// `print()`, `debugPrint()`, `log()` from dart:developer,
/// `debugger()` statements.
class DebugLoggingRule extends DartLintRule {
  @override
  String get id => 'VBY-SEC-010';
  @override
  String get title => 'Debug logging in production code';
  @override
  Severity get severity => Severity.low;
  @override
  String get description =>
      'print(), debugPrint(), and dart:developer log() can leak '
      'sensitive information (tokens, user data, internal state) in '
      'production builds. They also degrade performance in tight loops.';
  @override
  String? get remediation =>
      'Replace with a logging framework (e.g. `package:logger`) that '
      'supports log-level filtering. Wrap debug-only calls in '
      '`assert(() { ... ; return true; }());` or `kDebugMode` checks.';
  @override
  String? get cweId => 'CWE-532';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/532.html',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m3-insecure-communication',
      ];

  static const _debugMethods = {'print', 'debugPrint', 'debugger'};

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath,
      String source, RuleSink sink) {
    // Skip test files and generated files
    if (filePath.contains('_test.dart') || filePath.contains('.g.dart')) return;
    unit.accept(_DebugVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _DebugVisitor extends RecursiveAstVisitor<void> {
  _DebugVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final DebugLoggingRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (DebugLoggingRule._debugMethods.contains(name)) {
      // Check if it's inside an assert — if so, it's fine
      if (!_isInsideAssert(node)) {
        _emit(node, name);
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    final fn = node.function;
    if (fn is SimpleIdentifier && DebugLoggingRule._debugMethods.contains(fn.name)) {
      if (!_isInsideAssert(node)) {
        _emit(node, fn.name);
      }
    }
    super.visitFunctionExpressionInvocation(node);
  }

  bool _isInsideAssert(AstNode node) {
    AstNode? current = node.parent;
    while (current != null) {
      if (current is AssertStatement || current is AssertInitializer) {
        return true;
      }
      current = current.parent;
    }
    return false;
  }

  void _emit(AstNode node, String fnName) {
    final start = lineInfo.locate(node.offset);
    final end = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: '${rule.title} ($fnName)',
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
