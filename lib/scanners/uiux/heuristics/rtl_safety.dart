import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../../sast_dart_analyzer/rule_base.dart';

class RtlSafetyRule extends DartLintRule {
  @override
  String get id => 'VBY-UIX-003';
  @override
  String get title => 'Non-directional EdgeInsets in potential RTL context';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'EdgeInsets.only(left: ...) or EdgeInsets.symmetric(horizontal: ...) is used instead of EdgeInsetsDirectional. In RTL languages (Arabic, Hebrew), "left" and "right" are not flipped automatically, causing layout reversal. Use EdgeInsetsDirectional or EdgeInsets.symmetric for bidirectional safety.';
  @override
  String? get remediation =>
      'Replace EdgeInsets.only(left: X, right: Y) with EdgeInsetsDirectional.only(start: X, end: Y). Replace EdgeInsets.symmetric(horizontal: X) with EdgeInsets.symmetric(horizontal: X) — this one is safe, but EdgeInsetsDirectional.horizontal is preferred for consistency.';
  @override
  String? get cweId => 'CWE-1078';
  @override
  List<String> get references => const [
        'https://docs.flutter.dev/development/ui/layout/rtl',
        'https://api.flutter.dev/flutter/painting/EdgeInsetsDirectional-class.html',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_RtlSafetyVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _RtlSafetyVisitor extends RecursiveAstVisitor<void> {
  _RtlSafetyVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final RtlSafetyRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final typeName = node.constructorName.type.name2.lexeme;
    if (typeName == 'EdgeInsets') {
      _checkEdgeInsets(node);
    }
    super.visitInstanceCreationExpression(node);
  }

  void _checkEdgeInsets(InstanceCreationExpression node) {
    final namedArgs = <String, Expression>{};
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression) {
        namedArgs[arg.name.label.name] = arg.expression;
      }
    }

    final hasLeft = namedArgs.containsKey('left');
    final hasRight = namedArgs.containsKey('right');

    if (hasLeft || hasRight) {
      final detail = <String>[];
      if (hasLeft) detail.add('left');
      if (hasRight) detail.add('right');
      _emit(node, 'EdgeInsets.${_constructorName(namedArgs)} uses ${detail.join(", ")} — use EdgeInsetsDirectional instead');
    }
  }

  String _constructorName(Map<String, Expression> args) {
    if (args.containsKey('left') || args.containsKey('right') ||
        args.containsKey('top') || args.containsKey('bottom')) {
      return 'only';
    }
    return 'ctor';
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
