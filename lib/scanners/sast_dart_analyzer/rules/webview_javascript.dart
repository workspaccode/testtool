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
    // Pass 1: gather any local variable assigned `JavaScriptMode.unrestricted`.
    final taintedVars = <String>{};
    unit.accept(_TaintCollector(taintedVars));

    // Pass 2: flag any `setJavaScriptMode(...)` whose argument is either
    //  - the literal `JavaScriptMode.unrestricted` (or expression that contains it)
    //  - an identifier whose name is in `taintedVars`
    //  - anything else (low confidence — emit Severity.low for manual review)
    unit.accept(_WebViewVisitor(this, lineInfo, filePath, source, sink, taintedVars));
  }
}

class _TaintCollector extends RecursiveAstVisitor<void> {
  _TaintCollector(this.tainted);
  final Set<String> tainted;

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final init = node.initializer?.toSource() ?? '';
    if (init.contains('JavaScriptMode.unrestricted') || init.contains('.unrestricted')) {
      tainted.add(node.name.lexeme);
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final rhs = node.rightHandSide.toSource();
    if (rhs.contains('JavaScriptMode.unrestricted') || rhs.contains('.unrestricted')) {
      final lhs = node.leftHandSide;
      if (lhs is SimpleIdentifier) tainted.add(lhs.name);
    }
    super.visitAssignmentExpression(node);
  }
}

class _WebViewVisitor extends RecursiveAstVisitor<void> {
  _WebViewVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink, this.taintedVars);
  final WebViewJavaScriptRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;
  final Set<String> taintedVars;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'setJavaScriptMode') {
      final arg = node.argumentList.arguments.firstOrNull;
      if (arg != null) {
        final argSrc = arg.toSource();
        final direct = argSrc.contains('unrestricted');
        final viaVar = arg is SimpleIdentifier && taintedVars.contains(arg.name);
        if (direct || viaVar) {
          _emit(node, rule.severity);
        } else if (arg is SimpleIdentifier) {
          // Unresolved local variable — can't prove safe, flag low for review.
          // Literal property access like `JavaScriptMode.disabled` is *not*
          // a SimpleIdentifier (it's PrefixedIdentifier) so we skip those.
          _emit(node, Severity.low,
              titleSuffix: ' (indirect — manual review)');
        }
      }
    }
    super.visitMethodInvocation(node);
  }

  void _emit(MethodInvocation node, Severity sev, {String titleSuffix = ''}) {
    final start = lineInfo.locate(node.offset);
    final end = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: '${rule.title}$titleSuffix',
      description: rule.description,
      severity: sev,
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
