import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class WebViewJavaScriptRule extends DartLintRule {
  @override
  String get id => 'VBY-WEB-001';
  @override
  String get title => 'WebView JavaScript mode set to unrestricted';
  @override
  Severity get severity => Severity.high;
  @override
  String get description =>
      'Enabling JavaScriptMode.unrestricted lets arbitrary loaded pages execute JS. Combined with loadRequest of untrusted URLs this enables XSS-on-WebView attacks.';
  @override
  String? get remediation =>
      'Use JavaScriptMode.disabled and only enable on a per-domain allowlist. Validate every URL before loadRequest.';
  @override
  String? get cweId => 'CWE-79';
  @override
  List<String> get references => const [
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m4-insufficient-input-output-validation',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_WebViewVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _WebViewVisitor extends RecursiveAstVisitor<void> {
  _WebViewVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final WebViewJavaScriptRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'setJavaScriptMode') {
      final arg = node.argumentList.arguments.firstOrNull?.toSource();
      if (arg != null && arg.contains('unrestricted')) {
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
