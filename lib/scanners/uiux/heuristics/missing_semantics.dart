import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../../sast_dart_analyzer/rule_base.dart';

class MissingSemanticsRule extends DartLintRule {
  @override
  String get id => 'VBY-UIX-002';
  @override
  String get title => 'Missing semantic label';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'An Image widget is used without a semanticLabel. Screen readers cannot describe unlabeled images, which breaks accessibility for visually impaired users.';
  @override
  String? get remediation =>
      'Add a descriptive semanticLabel to the Image widget. If the image is purely decorative, pass an empty string semanticLabel: "" and set excludeFromSemantics: true on the parent.';
  @override
  String? get cweId => 'CWE-1078';
  @override
  List<String> get references => const [
        'https://docs.flutter.dev/development/ui/accessibility-and-localization/accessibility',
        'https://www.w3.org/WAI/tutorials/images/',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_MissingSemanticsVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _MissingSemanticsVisitor extends RecursiveAstVisitor<void> {
  _MissingSemanticsVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final MissingSemanticsRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final typeName = node.constructorName.type.name2.lexeme;
    if (typeName == 'Image' || typeName == 'Image.network' || typeName == 'Image.asset' || typeName == 'Image.file') {
      _checkImage(node);
    } else if (typeName == 'Icon') {
      _checkIcon(node);
    }
    super.visitInstanceCreationExpression(node);
  }

  void _checkImage(InstanceCreationExpression node) {
    final hasLabel = _hasNamedArg(node, 'semanticLabel');
    final hasExclude = _hasNamedArg(node, 'excludeFromSemantics');
    if (!hasLabel && !hasExclude) {
      _emit(node, 'Image without semanticLabel or excludeFromSemantics');
    }
  }

  void _checkIcon(InstanceCreationExpression node) {
    final hasLabel = _hasNamedArg(node, 'semanticLabel');
    if (!hasLabel) {
      _emit(node, 'Icon without semanticLabel');
    }
  }

  bool _hasNamedArg(InstanceCreationExpression node, String name) {
    return node.argumentList.arguments.any((arg) {
      if (arg is NamedExpression) return arg.name.label.name == name;
      return false;
    });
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
