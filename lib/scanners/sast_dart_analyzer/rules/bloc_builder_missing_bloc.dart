import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-BLOC-003 — BlocBuilder/BlocListener missing bloc parameter.
class BlocBuilderMissingBlocRule extends DartLintRule {
  @override
  String get id => 'VBY-BLOC-003';
  @override
  String get title => 'BlocBuilder/BlocListener missing bloc parameter';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'A BlocBuilder, BlocListener, BlocConsumer, or BlocSelector was instantiated without an explicit bloc parameter, but a Bloc or Cubit variable is available in the local context. If this references a bloc that isn\'t the nearest BlocProvider ancestor, you must pass the bloc parameter explicitly.';
  @override
  String? get remediation =>
      'Pass the explicit bloc parameter, e.g.: `BlocBuilder<MyBloc, MyState>(bloc: myBlocInstance, builder: ...)`';
  @override
  List<String> get references => const [
        'https://pub.dev/documentation/flutter_bloc/latest/flutter_bloc/BlocBuilder-class.html',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_BlocBuilderVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _BlocBuilderVisitor extends RecursiveAstVisitor<void> {
  _BlocBuilderVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final BlocBuilderMissingBlocRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  final Set<String> _classBlocFields = {};

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    _classBlocFields.clear();
    for (final member in node.members) {
      if (member is FieldDeclaration) {
        for (final variable in member.fields.variables) {
          final name = variable.name.lexeme;
          final type = member.fields.type?.toSource() ?? '';
          if (_isBlocOrCubitName(name) || _isBlocOrCubitName(type)) {
            _classBlocFields.add(name);
          }
        }
      }
    }
    super.visitClassDeclaration(node);
    _classBlocFields.clear();
  }

  bool _isBlocOrCubitName(String text) {
    final lower = text.toLowerCase();
    return lower.contains('bloc') || lower.contains('cubit');
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _checkFunctionOrMethod(node.body, node.parameters);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _checkFunctionOrMethod(node.functionExpression.body, node.functionExpression.parameters);
    super.visitFunctionDeclaration(node);
  }

  void _checkFunctionOrMethod(FunctionBody body, FormalParameterList? parameters) {
    // Find all parameters that are Blocs/Cubits
    final blocVars = <String>{..._classBlocFields};
    if (parameters != null) {
      for (final param in parameters.parameters) {
        final name = param.name?.lexeme ?? '';
        final type = param.toSource();
        if (_isBlocOrCubitName(name) || _isBlocOrCubitName(type)) {
          blocVars.add(name);
        }
      }
    }

    // Find all local variables in the body that are Blocs/Cubits
    final varCollector = _LocalBlocVarCollector(this);
    body.accept(varCollector);
    blocVars.addAll(varCollector.blocVars);

    if (blocVars.isNotEmpty) {
      // Look for BlocBuilder/BlocListener/BlocConsumer/BlocSelector with missing 'bloc' parameter
      final checker = _BlocInstantiationChecker(rule, lineInfo, filePath, source, sink);
      body.accept(checker);
    }
  }
}

class _LocalBlocVarCollector extends RecursiveAstVisitor<void> {
  _LocalBlocVarCollector(this.parent);
  final _BlocBuilderVisitor parent;
  final Set<String> blocVars = {};

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final name = node.name.lexeme;
    final parentDecl = node.parent;
    String type = '';
    if (parentDecl is VariableDeclarationList) {
      type = parentDecl.type?.toSource() ?? '';
    }
    if (parent._isBlocOrCubitName(name) || parent._isBlocOrCubitName(type)) {
      blocVars.add(name);
    }
    super.visitVariableDeclaration(node);
  }
}

class _BlocInstantiationChecker extends RecursiveAstVisitor<void> {
  _BlocInstantiationChecker(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final BlocBuilderMissingBlocRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  static const _blocWidgets = <String>{
    'BlocBuilder', 'BlocListener', 'BlocConsumer', 'BlocSelector'
  };

  void _check(AstNode node, String typeName, ArgumentList argumentList) {
    if (_blocWidgets.contains(typeName)) {
      // Check if there is a named argument 'bloc'
      var hasBlocArg = false;
      for (final arg in argumentList.arguments) {
        if (arg is NamedExpression && arg.name.label.name == 'bloc') {
          hasBlocArg = true;
          break;
        }
      }

      if (!hasBlocArg) {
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
          snippet: lineInfo.snippet(source, node.offset, node.end),
          remediation: rule.remediation,
          references: rule.references,
        ));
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
