import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class InsecureRandomRule extends DartLintRule {
  @override
  String get id => 'VBY-CRYPTO-001';
  @override
  String get title => 'Insecure Random() used';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'dart:math Random() is a PRNG seeded with predictable values. Using it for tokens, session ids, nonces, or password resets exposes those values to prediction.';
  @override
  String? get remediation => 'Use Random.secure() for any security-sensitive randomness.';
  @override
  String? get cweId => 'CWE-338';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/338.html',
        'https://api.dart.dev/stable/dart-math/Random/Random.secure.html',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_RandomVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _RandomVisitor extends RecursiveAstVisitor<void> {
  _RandomVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final InsecureRandomRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final typeName = node.constructorName.type.toSource();
    final ctorName = node.constructorName.name?.name;
    if (typeName == 'Random' && ctorName != 'secure') {
      _emit(node.offset, node.end);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null && node.methodName.name == 'Random') {
      _emit(node.offset, node.end);
    }
    super.visitMethodInvocation(node);
  }

  void _emit(int offset, int end) {
    final start = lineInfo.locate(offset);
    final last = lineInfo.locate(end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: rule.title,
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
  }
}
