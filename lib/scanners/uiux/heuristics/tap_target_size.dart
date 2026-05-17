import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../../sast_dart_analyzer/rule_base.dart';

class TapTargetSizeRule extends DartLintRule {
  @override
  String get id => 'VBY-UIX-001';
  @override
  String get title => 'Tap target too small';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'A tappable widget (InkWell, GestureDetector, TextButton, etc.) is wrapped in a container smaller than 48×48 logical pixels. Material Design and WCAG recommend a minimum tap target of 48×48 for touch accessibility.';
  @override
  String? get remediation =>
      'Wrap the widget in a SizedBox(minWidth: 48, minHeight: 48) or use InkWell.minimumSize / TextButton.styleFrom(minimumSize: Size(48, 48)).';
  @override
  String? get cweId => 'CWE-1078';
  @override
  List<String> get references => const [
        'https://m3.material.io/foundations/accessible-design/accessibility-basics',
        'https://www.w3.org/WAI/WCAG21/Understanding/target-size.html',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_TapTargetVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _TapTargetVisitor extends RecursiveAstVisitor<void> {
  _TapTargetVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final TapTargetSizeRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    String? typeName;
    try {
      typeName = node.constructorName.type.name2.lexeme;
    } catch (_) {
      // Some analyzer versions / prefixed type references can throw on .name2.
      // Fall back to source-text extraction for the type-name token.
      final src = node.constructorName.type.toSource();
      typeName = src.split(RegExp(r'[<\s.(]')).first;
    }
    if (typeName == 'SizedBox') {
      _checkSizedBox(node);
    } else if (typeName == 'ConstrainedBox') {
      _checkConstrainedBox(node);
    }
    super.visitInstanceCreationExpression(node);
  }

  void _checkSizedBox(InstanceCreationExpression node) {
    String? w, h;
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression) {
        final name = arg.name.label.name;
        if (name == 'width') w = _extractLiteral(arg.expression);
        if (name == 'height') h = _extractLiteral(arg.expression);
      }
    }
    if (w != null && double.tryParse(w) != null && double.parse(w) < 48) {
      _emit(node, 'width=$w');
    }
    if (h != null && double.tryParse(h) != null && double.parse(h) < 48) {
      _emit(node, 'height=$h');
    }
  }

  void _checkConstrainedBox(InstanceCreationExpression node) {
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression && arg.name.label.name == 'constraints') {
        final expr = arg.expression;
        if (expr is InstanceCreationExpression) {
          String cName;
          try {
            cName = expr.constructorName.type.name2.lexeme;
          } catch (_) {
            cName = expr.constructorName.type.toSource().split(RegExp(r'[<\s.(]')).first;
          }
          if (cName == 'BoxConstraints') {
            String? mw, mh;
            for (final cArg in expr.argumentList.arguments) {
              if (cArg is NamedExpression) {
                final n = cArg.name.label.name;
                if (n == 'minWidth') mw = _extractLiteral(cArg.expression);
                if (n == 'minHeight') mh = _extractLiteral(cArg.expression);
              }
            }
            if (mw != null && double.tryParse(mw) != null && double.parse(mw) < 48) {
              _emit(node, 'minWidth=$mw');
            }
            if (mh != null && double.tryParse(mh) != null && double.parse(mh) < 48) {
              _emit(node, 'minHeight=$mh');
            }
          }
        }
      }
    }
  }

  void _emit(InstanceCreationExpression node, String detail) {
    final start = lineInfo.locate(node.offset);
    final last = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: '${rule.title} ($detail)',
      description: rule.description,
      severity: rule.severity,
      filePath: filePath,
      startLine: start.line,
      startColumn: start.column,
      endLine: last.line,
      endColumn: last.column,
      snippet: lineInfo.snippet(source, node.offset, node.end),
      remediation: rule.remediation,
      cweId: rule.cweId,
      references: rule.references,
    ));
  }

  String? _extractLiteral(Expression expr) {
    if (expr is IntegerLiteral) return expr.value.toString();
    if (expr is DoubleLiteral) return expr.value.toString();
    return null;
  }
}
