import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-BLOC-002 — close() override must call super.close().
class BlocCloseRule extends DartLintRule {
  @override
  String get id => 'VBY-BLOC-002';
  @override
  String get title => 'close() override missing super.close()';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'Every close() override in a Bloc or Cubit must call super.close() to ensure that resources are cleaned up properly and to prevent memory leaks.';
  @override
  String? get remediation =>
      'Add super.close() (usually as the last statement) inside the close() method.';
  @override
  List<String> get references => const [
        'https://pub.dev/documentation/bloc/latest/bloc/Bloc/close.html',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_CloseVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _CloseVisitor extends RecursiveAstVisitor<void> {
  _CloseVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final BlocCloseRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (_isBlocOrCubitClass(node)) {
      for (final member in node.members) {
        if (member is MethodDeclaration && member.name.lexeme == 'close') {
          if (!_callsSuperClose(member)) {
            final start = lineInfo.locate(member.offset);
            final end = lineInfo.locate(member.end);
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
              snippet: lineInfo.snippet(source, member.offset, member.end),
              remediation: rule.remediation,
              references: rule.references,
            ));
          }
        }
      }
    }
    super.visitClassDeclaration(node);
  }

  bool _isBlocOrCubitClass(ClassDeclaration node) {
    final name = node.name.lexeme;
    if (name.endsWith('Bloc') || name.endsWith('Cubit')) return true;

    final extendsClause = node.extendsClause;
    if (extendsClause != null) {
      final superClassName = extendsClause.superclass.toSource();
      if (superClassName.contains('Bloc') || superClassName.contains('Cubit')) {
        return true;
      }
    }
    return false;
  }

  bool _callsSuperClose(MethodDeclaration method) {
    final visitor = _SuperCloseFinder();
    method.body.accept(visitor);
    return visitor.found;
  }
}

class _SuperCloseFinder extends RecursiveAstVisitor<void> {
  bool found = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'close' && node.target is SuperExpression) {
      found = true;
    }
    super.visitMethodInvocation(node);
  }
}
