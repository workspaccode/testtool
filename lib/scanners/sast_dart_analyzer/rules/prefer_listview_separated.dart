import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-PERF-004 — Prefer ListView.separated over manual separator check.
class PreferListViewSeparatedRule extends DartLintRule {
  @override
  String get id => 'VBY-PERF-004';
  @override
  String get title => 'Manual separator in loop';
  @override
  Severity get severity => Severity.low;
  @override
  String get description =>
      'Found a manual separator check (e.g. `index < items.length - 1` or `index != items.length - 1`) inside a List.generate or loop body. In Flutter, using `ListView.separated` is the preferred and highly optimized way to render separators between items, which also supports lazy loading and automatically manages spacing.';
  @override
  String? get remediation =>
      'Refactor this loop/generator to use `ListView.separated` with a `separatorBuilder` callback, or use a custom helper if rendering inside a Column.';
  @override
  List<String> get references => const [
        'https://api.flutter.dev/flutter/widgets/ListView/ListView.separated.html',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_ListViewSeparatedVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _ListViewSeparatedVisitor extends RecursiveAstVisitor<void> {
  _ListViewSeparatedVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final PreferListViewSeparatedRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'generate') {
      final target = node.target?.toSource();
      if (target == 'List' || target == null) {
        // This is List.generate
        final arguments = node.argumentList.arguments;
        if (arguments.length >= 2) {
          final generatorArg = arguments[1];
          if (generatorArg is FunctionExpression) {
            final params = generatorArg.parameters?.parameters;
            if (params != null && params.isNotEmpty) {
              final indexVar = params.first.name?.lexeme;
              if (indexVar != null) {
                final finder = _ManualSeparatorFinder(indexVar);
                generatorArg.body.accept(finder);
                if (finder.found) {
                  _emit(node);
                }
              }
            }
          }
        }
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    // Try to extract loop variable name
    String? indexVar;
    final parts = node.forLoopParts;
    if (parts is ForPartsWithDeclarations) {
      final variables = parts.variables.variables;
      if (variables.isNotEmpty) {
        indexVar = variables.first.name.lexeme;
      }
    } else if (parts is ForPartsWithExpression) {
      final expr = parts.initialization;
      if (expr is AssignmentExpression) {
        indexVar = expr.leftHandSide.toSource();
      }
    }

    if (indexVar != null) {
      final finder = _ManualSeparatorFinder(indexVar);
      node.body.accept(finder);
      if (finder.found) {
        _emit(node);
      }
    }
    super.visitForStatement(node);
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
      references: rule.references,
    ));
  }
}

class _ManualSeparatorFinder extends RecursiveAstVisitor<void> {
  _ManualSeparatorFinder(this.indexVarName);
  final String indexVarName;
  bool found = false;

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final left = node.leftOperand.toSource().trim();
    final op = node.operator.lexeme;
    final right = node.rightOperand.toSource().trim();

    if (left == indexVarName && (op == '<' || op == '!=')) {
      if (right.contains('-') && right.endsWith('1')) {
        found = true;
      }
    }
    super.visitBinaryExpression(node);
  }
}
