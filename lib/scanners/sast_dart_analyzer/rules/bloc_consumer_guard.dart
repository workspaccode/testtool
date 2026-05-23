import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-STATE-002 — BlocConsumer must guard state changes.
class BlocConsumerGuardRule extends DartLintRule {
  @override
  String get id => 'VBY-STATE-002';
  @override
  String get title => 'Unguarded state access in BlocConsumer';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'BlocConsumer builder or listener accesses state properties directly without checking the state type first (e.g. using `if (state is MyState)` or `state.when()`). This can lead to runtime NoSuchMethodError/NullPointer exceptions when state changes to a different state type (like Loading or Error) that doesn\'t have those fields.';
  @override
  String? get remediation =>
      'Add a type guard (e.g., `if (state is SuccessState)`) or use pattern matching/sealed class fold methods like `state.when(...)` before accessing specific state fields.';
  @override
  List<String> get references => const [
        'https://bloclibrary.dev/#/flutterbloccoreconcepts?id=blocconsumer',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_GuardVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _GuardVisitor extends RecursiveAstVisitor<void> {
  _GuardVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final BlocConsumerGuardRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  void _check(AstNode node, String typeName, ArgumentList argumentList) {
    if (typeName == 'BlocConsumer') {
      for (final arg in argumentList.arguments) {
        if (arg is NamedExpression && (arg.name.label.name == 'builder' || arg.name.label.name == 'listener')) {
          final expr = arg.expression;
          if (expr is FunctionExpression) {
            final params = expr.parameters?.parameters;
            if (params != null && params.length >= 2) {
              final stateVarName = params[1].name?.lexeme;
              if (stateVarName != null) {
                final finder = _StateUsageFinder(stateVarName);
                expr.body.accept(finder);

                if (finder.hasPropertyAccess && !finder.hasGuard) {
                  final start = lineInfo.locate(arg.offset);
                  final end = lineInfo.locate(arg.end);
                  sink.emit(RuleFinding(
                    ruleId: rule.id,
                    title: '${rule.title} (${arg.name.label.name})',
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
}

class _StateUsageFinder extends RecursiveAstVisitor<void> {
  _StateUsageFinder(this.stateVarName);
  final String stateVarName;

  bool hasPropertyAccess = false;
  bool hasGuard = false;

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (node.target?.toSource() == stateVarName) {
      hasPropertyAccess = true;
    }
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (node.prefix.name == stateVarName) {
      hasPropertyAccess = true;
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final targetStr = node.target?.toSource();
    if (targetStr == stateVarName) {
      final name = node.methodName.name;
      if (name == 'when' || name == 'maybeWhen' || name == 'map' || name == 'maybeMap') {
        hasGuard = true;
      } else {
        hasPropertyAccess = true;
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitIsExpression(IsExpression node) {
    if (node.expression.toSource() == stateVarName) {
      hasGuard = true;
    }
    super.visitIsExpression(node);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    if (node.expression.toSource() == stateVarName) {
      hasGuard = true;
    }
    super.visitSwitchStatement(node);
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    if (node.expression.toSource() == stateVarName) {
      hasGuard = true;
    }
    super.visitSwitchExpression(node);
  }
}
