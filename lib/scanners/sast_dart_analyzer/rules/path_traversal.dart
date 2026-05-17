import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class PathTraversalRule extends DartLintRule {
  @override
  String get id => 'VBY-FS-001';
  @override
  String get title => 'Possible path traversal — interpolated file path';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'File / Directory constructor receives an interpolated path. Without normalization a "../" segment can escape the intended directory.';
  @override
  String? get remediation =>
      'Resolve the candidate with path.normalize + path.canonicalize, then assert the result startsWith the allowed base directory.';
  @override
  String? get cweId => 'CWE-22';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/22.html',
      ];

  static const _fsTypes = {'File', 'Directory', 'Link'};

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_Visitor(this, lineInfo, filePath, source, sink));
  }
}

class _Visitor extends RecursiveAstVisitor<void> {
  _Visitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final PathTraversalRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final typeName = node.constructorName.type.toSource();
    if (PathTraversalRule._fsTypes.contains(typeName)) {
      final first = node.argumentList.arguments.firstOrNull;
      if (first is StringInterpolation) {
        _emit(node);
      }
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null &&
        PathTraversalRule._fsTypes.contains(node.methodName.name)) {
      final first = node.argumentList.arguments.firstOrNull;
      if (first is StringInterpolation) {
        _emit(node);
      }
    }
    super.visitMethodInvocation(node);
  }

  void _emit(AstNode node) {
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
