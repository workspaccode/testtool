import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-PERF-001 — Common Flutter widget instances that could be `const` but
/// aren't. Const constructors let Flutter reuse the same widget instance
/// across rebuilds, cutting GC pressure and skipping needless rebuilds.
class MissingConstRule extends DartLintRule {
  @override
  String get id => 'VBY-PERF-001';
  @override
  String get title => 'Widget could be const';
  @override
  Severity get severity => Severity.low;
  @override
  String get description =>
      'A common Flutter widget is constructed with only literal arguments but without the `const` keyword. Adding `const` lets the framework reuse the same widget instance, skipping diff + rebuild work.';
  @override
  String? get remediation =>
      'Prepend `const`: `const Text("hello")` instead of `Text("hello")`. If your IDE has the `prefer_const_constructors` lint enabled it will offer a quick-fix automatically.';
  @override
  List<String> get references => const [
        'https://dart.dev/tools/linter-rules/prefer_const_constructors',
        'https://docs.flutter.dev/perf/best-practices',
      ];

  // Widgets where const constructor exists and is commonly missed.
  static const _candidates = <String>{
    'Text', 'SizedBox', 'Padding', 'Icon', 'Spacer',
    'Center', 'Container', 'Divider', 'VerticalDivider',
    'CircularProgressIndicator', 'LinearProgressIndicator',
    'BackButton', 'CloseButton', 'AboutListTile',
    'EdgeInsets', 'BoxConstraints', 'Duration',
  };

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_ConstVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _ConstVisitor extends RecursiveAstVisitor<void> {
  _ConstVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final MissingConstRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!node.isConst) {
      String typeName;
      try {
        typeName = node.constructorName.type.name2.lexeme;
      } catch (_) {
        typeName = node.constructorName.type.toSource().split(RegExp(r'[<\s.(]')).first;
      }
      if (MissingConstRule._candidates.contains(typeName) && _allArgsLiteral(node)) {
        _emit(node, typeName);
      }
    }
    super.visitInstanceCreationExpression(node);
  }

  bool _allArgsLiteral(InstanceCreationExpression node) {
    for (final arg in node.argumentList.arguments) {
      final expr = arg is NamedExpression ? arg.expression : arg;
      if (!_isLiteralLike(expr)) return false;
    }
    return true;
  }

  bool _isLiteralLike(Expression e) {
    if (e is StringLiteral || e is IntegerLiteral || e is DoubleLiteral ||
        e is BooleanLiteral || e is NullLiteral || e is SymbolLiteral) {
      return true;
    }
    if (e is PrefixedIdentifier) return true; // e.g. Colors.red
    if (e is InstanceCreationExpression && e.isConst) return true;
    if (e is ListLiteral) return e.elements.whereType<Expression>().every(_isLiteralLike);
    if (e is SetOrMapLiteral) return true;
    return false;
  }

  void _emit(InstanceCreationExpression node, String typeName) {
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
