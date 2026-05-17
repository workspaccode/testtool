import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class UnsafeDeepLinkRule extends DartLintRule {
  @override
  String get id => 'VBY-NAV-001';
  @override
  String get title => 'Deep link consumed without host / scheme validation';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'A value from getInitialUri / uriLinkStream is passed directly to a navigator or launchUrl. Any app on the device can craft a malicious deep link to drive your routes.';
  @override
  String? get remediation =>
      'Validate uri.scheme and uri.host against a whitelist, then map the path to a known route table.';
  @override
  String? get cweId => 'CWE-939';
  @override
  List<String> get references => const [
        'https://developer.android.com/training/app-links/deep-linking',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m4-insufficient-input-output-validation',
      ];

  static const _deepLinkSources = {
    'getInitialUri',
    'uriLinkStream',
    'getInitialAppLink',
    'appLinkStream',
  };

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_Visitor(this, lineInfo, filePath, source, sink));
  }
}

class _Visitor extends RecursiveAstVisitor<void> {
  _Visitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final UnsafeDeepLinkRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (UnsafeDeepLinkRule._deepLinkSources.contains(node.methodName.name)) {
      final parent = node.parent;
      if (parent != null) {
        final containingSource = _containingStatementSource(node);
        if (containingSource != null) {
          final navUse = RegExp(r'\b(launchUrl|push|go|pushNamed|launch)\(').hasMatch(containingSource);
          final validated = RegExp(r'\b(host|scheme)\b').hasMatch(containingSource);
          if (navUse && !validated) {
            _emit(node.offset, node.end);
          }
        }
      }
    }
    super.visitMethodInvocation(node);
  }

  String? _containingStatementSource(AstNode start) {
    AstNode? cur = start;
    while (cur != null && cur is! FunctionBody) {
      cur = cur.parent;
    }
    return cur?.toSource();
  }

  void _emit(int offset, int end) {
    final start = lineInfo.locate(offset);
    final last = lineInfo.locate(end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: rule.title,
      description: rule.description,
      severity: rule.severity,
      filePath: filePath,
      startLine: start.line,
      startColumn: start.column,
      endLine: last.line,
      endColumn: last.column,
      snippet: lineInfo.snippet(source, offset, end),
      remediation: rule.remediation,
      cweId: rule.cweId,
      references: rule.references,
    ));
  }
}
