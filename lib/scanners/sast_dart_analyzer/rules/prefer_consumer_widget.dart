import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-STATE-003 — Prefer ConsumerWidget/StatelessWidget over StatefulWidget.
class PreferConsumerWidgetRule extends DartLintRule {
  @override
  String get id => 'VBY-STATE-003';
  @override
  String get title => 'Unnecessary StatefulWidget';
  @override
  Severity get severity => Severity.low;
  @override
  String get description =>
      'This StatefulWidget does not define any mutable state fields (non-final variables) or call setState(). If the only reason for it is watching or listening to a Bloc, Cubit, or Riverpod Provider, you should use ConsumerWidget (for Riverpod) or BlocBuilder/StatelessWidget (for Bloc) to reduce boilerplate and improve rendering performance.';
  @override
  String? get remediation =>
      'Change the class to extend StatelessWidget/ConsumerWidget and use context.watch() or ref.watch() in the build method instead of using a StatefulWidget/State companion.';
  @override
  List<String> get references => const [
        'https://riverpod.dev/docs/concepts/about_hooks_and_consumer',
        'https://api.flutter.dev/flutter/widgets/StatefulWidget-class.html',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_StatefulWidgetVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _StatefulWidgetVisitor extends RecursiveAstVisitor<void> {
  _StatefulWidgetVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final PreferConsumerWidgetRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  final Map<String, ClassDeclaration> _statefulWidgets = {};
  final List<_StateClassInfo> _stateClasses = [];

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final extendsClause = node.extendsClause;
    if (extendsClause != null) {
      final superName = extendsClause.superclass.toSource();
      if (superName == 'StatefulWidget' || superName == 'ConsumerStatefulWidget') {
        _statefulWidgets[node.name.lexeme] = node;
      } else if (superName.startsWith('State<') || superName.startsWith('ConsumerState<')) {
        // Extract widget type from State<WidgetType> or ConsumerState<WidgetType>
        var widgetName = '';
        final typeArgs = extendsClause.superclass.typeArguments;
        if (typeArgs != null && typeArgs.arguments.isNotEmpty) {
          widgetName = typeArgs.arguments.first.toSource();
        } else {
          // fallback to name matching: _WidgetNameState -> WidgetName
          final stateName = node.name.lexeme;
          if (stateName.startsWith('_') && stateName.endsWith('State')) {
            widgetName = stateName.substring(1, stateName.length - 5);
          }
        }
        if (widgetName.isNotEmpty) {
          final analyzer = _StateClassAnalyzer();
          node.accept(analyzer);
          _stateClasses.add(_StateClassInfo(
            stateClassNode: node,
            widgetName: widgetName,
            isCandidateForStateless: analyzer.isCandidateForStateless,
          ));
        }
      }
    }
    super.visitClassDeclaration(node);
  }

  @override
  void visitCompilationUnit(CompilationUnit node) {
    _statefulWidgets.clear();
    _stateClasses.clear();
    super.visitCompilationUnit(node);

    // After scanning all classes in the compilation unit, match widgets and states
    for (final stateInfo in _stateClasses) {
      if (stateInfo.isCandidateForStateless) {
        final widgetNode = _statefulWidgets[stateInfo.widgetName];
        if (widgetNode != null) {
          final start = lineInfo.locate(widgetNode.offset);
          final end = lineInfo.locate(widgetNode.end);
          sink.emit(RuleFinding(
            ruleId: rule.id,
            title: '${rule.title} (${widgetNode.name.lexeme})',
            description: rule.description,
            severity: rule.severity,
            filePath: filePath,
            startLine: start.line,
            startColumn: start.column,
            endLine: end.line,
            endColumn: end.column,
            snippet: lineInfo.snippet(source, widgetNode.offset, widgetNode.end),
            remediation: rule.remediation,
            references: rule.references,
          ));
        }
      }
    }
  }
}

class _StateClassInfo {
  _StateClassInfo({
    required this.stateClassNode,
    required this.widgetName,
    required this.isCandidateForStateless,
  });
  final ClassDeclaration stateClassNode;
  final String widgetName;
  final bool isCandidateForStateless;
}

class _StateClassAnalyzer extends RecursiveAstVisitor<void> {
  bool isCandidateForStateless = true;

  static const _controllerTypes = <String>{
    'ScrollController',
    'TextEditingController',
    'PageController',
    'FocusNode',
    'AnimationController',
    'TabController',
    'UndoHistoryController',
    'SearchController',
  };

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!node.fields.isFinal) {
      // Check if it's a controller
      final typeStr = node.fields.type?.toSource() ?? '';
      if (!_controllerTypes.contains(typeStr)) {
        isCandidateForStateless = false;
      }
    }
    super.visitFieldDeclaration(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'setState') {
      isCandidateForStateless = false;
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final name = node.name.lexeme;
    if (name == 'didUpdateWidget' || name == 'didChangeDependencies') {
      isCandidateForStateless = false;
    }
    super.visitMethodDeclaration(node);
  }
}
