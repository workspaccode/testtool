import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-BE-001 — Tokens / API keys passed as URL query parameters.
///
/// Query strings show up in:
///  - server access logs
///  - browser history (for WebView loads)
///  - intermediary HTTP proxies
///  - the Referer header sent to third-party assets
/// Use headers (`Authorization: Bearer …`) or request body instead.
class BackendUrlSecurityRule extends DartLintRule {
  @override
  String get id => 'VBY-BE-001';
  @override
  String get title => 'Secret in URL query parameter';
  @override
  Severity get severity => Severity.high;
  @override
  String get description =>
      'API keys, tokens, and passwords appearing in URL query strings get logged by servers, proxies, and stored in browser history. Pass them via Authorization headers or POST body.';
  @override
  String? get remediation =>
      'Move the credential out of the URL: `dio.get(url, options: Options(headers: {"Authorization": "Bearer \$token"}))`. For OAuth flows, follow PKCE.';
  @override
  String? get cweId => 'CWE-598';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/598.html',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m1-improper-credential-usage',
      ];

  static final _queryParamPattern = RegExp(
    r'[?&](access_token|api_key|apikey|token|password|secret|auth|session_id|sid)=',
    caseSensitive: false,
  );

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_BackendVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _BackendVisitor extends RecursiveAstVisitor<void> {
  _BackendVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final BackendUrlSecurityRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    if (BackendUrlSecurityRule._queryParamPattern.hasMatch(node.value)) {
      _emit(node);
    }
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitStringInterpolation(StringInterpolation node) {
    final src = node.toSource();
    if (BackendUrlSecurityRule._queryParamPattern.hasMatch(src)) {
      _emit(node);
    }
    super.visitStringInterpolation(node);
  }

  void _emit(AstNode node) {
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
