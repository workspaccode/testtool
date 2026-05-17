import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class CommandInjectionRule extends DartLintRule {
  @override
  String get id => 'VBY-CMD-001';
  @override
  String get title => 'Possible command injection via Process / shell';
  @override
  Severity get severity => Severity.high;
  @override
  String get description =>
      'Process.run / Process.start / Shell.run called with runInShell:true and an interpolated command string. User input lands in shell parsing.';
  @override
  String? get remediation =>
      'Use Process.start with explicit argv (no shell) and never interpolate user data into the executable or args.';
  @override
  String? get cweId => 'CWE-78';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/78.html',
      ];

  static const _procMethods = {'run', 'start', 'runSync'};

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_Visitor(this, lineInfo, filePath, source, sink));
  }
}

class _Visitor extends RecursiveAstVisitor<void> {
  _Visitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final CommandInjectionRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target?.toSource();
    if ((target == 'Process' || target?.contains('Shell') == true) &&
        CommandInjectionRule._procMethods.contains(node.methodName.name)) {
      final args = node.argumentList.arguments;
      final hasShellTrue = args.any((a) =>
          a is NamedExpression &&
          a.name.label.name == 'runInShell' &&
          a.expression.toSource() == 'true');
      final firstInterp = args.isNotEmpty &&
          (args.first is StringInterpolation ||
              (args.first is BinaryExpression &&
                  (args.first as BinaryExpression).operator.lexeme == '+'));
      if (hasShellTrue || firstInterp) {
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
          cweId: rule.cweId,
          references: rule.references,
        ));
      }
    }
    super.visitMethodInvocation(node);
  }
}
