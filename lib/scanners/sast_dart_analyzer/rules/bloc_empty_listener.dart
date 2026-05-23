import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-BLOC-004 — BlocListener/BlocConsumer must have a non-empty listener callback.
class BlocEmptyListenerRule extends DartLintRule {
  @override
  String get id => 'VBY-BLOC-004';
  @override
  String get title => 'BlocListener/BlocConsumer has empty listener';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'A BlocListener or BlocConsumer has an empty or no-op listener callback. No-op listeners are dead code and waste processing/resource overhead.';
  @override
  String? get remediation =>
      'Implement the listener callback logic, or remove the BlocListener/BlocConsumer wrapper if it is no longer needed.';
  @override
  List<String> get references => const [
        'https://pub.dev/documentation/flutter_bloc/latest/flutter_bloc/BlocListener-class.html',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_EmptyListenerVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _EmptyListenerVisitor extends RecursiveAstVisitor<void> {
  _EmptyListenerVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final BlocEmptyListenerRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  static const _blocWidgets = <String>{'BlocListener', 'BlocConsumer'};

  void _check(AstNode node, String typeName, ArgumentList argumentList) {
    if (_blocWidgets.contains(typeName)) {
      for (final arg in argumentList.arguments) {
        if (arg is NamedExpression && arg.name.label.name == 'listener') {
          final expr = arg.expression;
          if (expr is FunctionExpression) {
            if (_isBodyEmpty(expr.body)) {
              final start = lineInfo.locate(node.offset);
              final end = lineInfo.locate(node.end);
              sink.emit(RuleFinding(
                ruleId: rule.id,
                title: '${rule.title} ($typeName)',
                description: rule.description,
                severity: rule.severity,
                filePath: filePath,
                startLine: start.line,
                startColumn: start.column,
                endLine: end.line,
                endColumn: end.column,
                snippet: lineInfo.snippet(source, arg.offset, arg.end),
                remediation: rule.remediation,
                references: rule.references,
              ));
            }
          }
        }
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    String typeName;
    try {
      typeName = node.constructorName.type.name2.lexeme;
    } catch (_) {
      typeName = node.constructorName.type.toSource().split(RegExp(r'[<\s.(]')).first;
    }
    _check(node, typeName, node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final typeName = node.methodName.name;
    _check(node, typeName, node.argumentList);
    super.visitMethodInvocation(node);
  }

  bool _isBodyEmpty(FunctionBody body) {
    if (body is BlockFunctionBody) {
      final statements = body.block.statements;
      return statements.isEmpty || statements.every((s) => s is EmptyStatement);
    } else if (body is ExpressionFunctionBody) {
      return body.expression is NullLiteral;
    }
    return false;
  }
}
