import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-BLOC-001 — emit() must only be called inside Bloc/Cubit methods.
class BlocEmitRule extends DartLintRule {
  @override
  String get id => 'VBY-BLOC-001';
  @override
  String get title => 'emit() called outside Bloc/Cubit';
  @override
  Severity get severity => Severity.high;
  @override
  String get description =>
      'emit() must only be called inside Bloc or Cubit class methods — never in UI widgets, repositories, use cases, or on external Bloc instances directly.';
  @override
  String? get remediation =>
      'Move state emission into a method inside the Bloc or Cubit itself. External components should invoke public methods/events on the Bloc instead of calling emit() directly.';
  @override
  List<String> get references => const [
        'https://bloclibrary.dev/#/architecture',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_EmitVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _EmitVisitor extends RecursiveAstVisitor<void> {
  _EmitVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final BlocEmitRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  ClassDeclaration? _currentClass;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final oldClass = _currentClass;
    _currentClass = node;
    super.visitClassDeclaration(node);
    _currentClass = oldClass;
  }

  bool _isBlocOrCubitClass(ClassDeclaration? node) {
    if (node == null) return false;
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

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'emit') {
      final target = node.target;
      final isSelfOrSuper = target == null || target is ThisExpression || target is SuperExpression;
      final inBlocOrCubit = _isBlocOrCubitClass(_currentClass);

      if (!inBlocOrCubit || !isSelfOrSuper) {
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
    super.visitMethodInvocation(node);
  }
}
