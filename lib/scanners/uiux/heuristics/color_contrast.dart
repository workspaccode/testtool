import 'dart:math' as math;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../../sast_dart_analyzer/rule_base.dart';

class ColorContrastRule extends DartLintRule {
  @override
  String get id => 'VBY-UIX-004';
  @override
  String get title => 'Low color contrast ratio';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'A ColorScheme or ThemeData defines foreground/background color pairs with a contrast ratio below 4.5:1 (WCAG AA). Low contrast makes text hard to read, especially for users with visual impairments.';
  @override
  String? get remediation =>
      'Increase the contrast ratio to at least 4.5:1 for normal text and 3:1 for large text. Use a contrast checker or the Material Design contrast tool.';
  @override
  String? get cweId => 'CWE-1078';
  @override
  List<String> get references => const [
        'https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum.html',
        'https://m3.material.io/styles/color/the-color-system/color-roles',
      ];

  static const _minRatio = 4.5;

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_ColorContrastVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _ColorContrastVisitor extends RecursiveAstVisitor<void> {
  _ColorContrastVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final ColorContrastRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  int? _parseColor(Expression expr) {
    if (expr is IntegerLiteral) return expr.value;
    return null;
  }

  double _relativeLuminance(int color) {
    final r = ((color >> 16) & 0xFF) / 255.0;
    final g = ((color >> 8) & 0xFF) / 255.0;
    final b = (color & 0xFF) / 255.0;
    double linearize(double c) => c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b);
  }

  double _contrastRatio(int c1, int c2) {
    final l1 = _relativeLuminance(c1);
    final l2 = _relativeLuminance(c2);
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final typeName = node.constructorName.type.name2.lexeme;
    if (typeName == 'ColorScheme') {
      _checkColorScheme(node);
    }
    super.visitInstanceCreationExpression(node);
  }

  void _checkColorScheme(InstanceCreationExpression node) {
    int? onSurface, surface;
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression) {
        final name = arg.name.label.name;
        if (name == 'onSurface') onSurface = _parseColor(arg.expression);
        if (name == 'surface') surface = _parseColor(arg.expression);
      }
    }
    if (onSurface != null && surface != null) {
      final ratio = _contrastRatio(onSurface, surface);
      if (ratio < ColorContrastRule._minRatio) {
        _emit(node, 'ColorScheme onSurface/surface contrast ${ratio.toStringAsFixed(2)}:1 < ${ColorContrastRule._minRatio}:1');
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
}
