import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../../sast_dart_analyzer/rule_base.dart';

class OverflowDetectorRule extends DartLintRule {
  @override
  String get id => 'VBY-UIX-005';
  @override
  String get title => 'Potential overflow in unbounded layout';
  @override
  Severity get severity => Severity.low;
  @override
  String get description =>
      'A Row or Column contains a child with a fixed width/height inside an unbounded constraint (e.g., inside a SingleChildScrollView). This will cause a RenderFlex overflow at runtime on smaller screens.';
  @override
  String? get remediation =>
      'Wrap the child in Expanded/Flexible, use mainAxisSize: MainAxisSize.min, or place the Row/Column inside a sized container. For scrollable lists, prefer ListView.builder over Row/Column with SingleChildScrollView.';
  @override
  String? get cweId => 'CWE-1078';
  @override
  List<String> get references => const [
        'https://docs.flutter.dev/ui/layout/constraints',
        'https://docs.flutter.dev/cookbook/layout/multi-screen-responsive',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_OverflowVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _OverflowVisitor extends RecursiveAstVisitor<void> {
  _OverflowVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final OverflowDetectorRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  bool _inScrollable = false;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final typeName = node.constructorName.type.name2.lexeme;
    if (typeName == 'SingleChildScrollView' ||
        typeName == 'ListView' ||
        typeName == 'GridView' ||
        typeName == 'CustomScrollView') {
      final wasInScrollable = _inScrollable;
      _inScrollable = true;
      super.visitInstanceCreationExpression(node);
      _inScrollable = wasInScrollable;
      return;
    }
    if ((typeName == 'Row' || typeName == 'Column') && _inScrollable) {
      _checkFlex(node);
    }
    super.visitInstanceCreationExpression(node);
  }

  void _checkFlex(InstanceCreationExpression node) {
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression && arg.name.label.name == 'children') {
        final childrenExpr = arg.expression;
        if (childrenExpr is ListLiteral) {
          for (final child in childrenExpr.elements) {
            if (child is InstanceCreationExpression) {
              final childType = child.constructorName.type.name2.lexeme;
              if (_hasFixedDimension(child)) {
                _emit(child, '$childType with fixed size inside scrollable ${node.constructorName.type.name2.lexeme}');
              }
            }
          }
        }
      }
    }
  }

  bool _hasFixedDimension(InstanceCreationExpression node) {
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression) {
        final name = arg.name.label.name;
        if (name == 'width' || name == 'height') {
          if (_isNumericLiteral(arg.expression)) return true;
        }
        if (name == 'constraints') {
          final expr = arg.expression;
          if (expr is InstanceCreationExpression) {
            final cName = expr.constructorName.type.name2.lexeme;
            if (cName == 'BoxConstraints') {
              for (final cArg in expr.argumentList.arguments) {
                if (cArg is NamedExpression) {
                  final cn = cArg.name.label.name;
                  if ((cn == 'minWidth' || cn == 'maxWidth' || cn == 'minHeight' || cn == 'maxHeight') &&
                      _isNumericLiteral(cArg.expression)) {
                    return true;
                  }
                }
              }
            }
          }
        }
      }
    }
    return false;
  }

  bool _isNumericLiteral(Expression expr) {
    return expr is IntegerLiteral || expr is DoubleLiteral;
  }

  void _emit(InstanceCreationExpression node, String detail) {
    final start = lineInfo.locate(node.offset);
    final last = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: '${rule.title}',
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
}
