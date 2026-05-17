import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class TrustAllCertsRule extends DartLintRule {
  @override
  String get id => 'VBY-NET-002';
  @override
  String get title => 'TLS certificate validation disabled';
  @override
  Severity get severity => Severity.critical;
  @override
  String get description =>
      'badCertificateCallback that always returns true (or a HttpClient with allowInsecureConnections) accepts any certificate, defeating TLS and exposing all traffic to MITM.';
  @override
  String? get remediation =>
      'Remove the override. If pinning is required, validate the certificate fingerprint explicitly against a stored allowlist.';
  @override
  String? get cweId => 'CWE-295';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/295.html',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m5-insecure-communication',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_Visitor(this, lineInfo, filePath, source, sink));
  }
}

class _Visitor extends RecursiveAstVisitor<void> {
  _Visitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final TrustAllCertsRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final lhs = node.leftHandSide.toSource();
    if (lhs.endsWith('.badCertificateCallback')) {
      final rhs = node.rightHandSide;
      if (_alwaysReturnsTrue(rhs)) {
        _emit(node.offset, node.end);
      }
    }
    super.visitAssignmentExpression(node);
  }

  bool _alwaysReturnsTrue(Expression e) {
    if (e is FunctionExpression) {
      final body = e.body;
      if (body is ExpressionFunctionBody) {
        return body.expression.toSource() == 'true';
      }
      if (body is BlockFunctionBody) {
        final src = body.toSource();
        return src.contains('return true');
      }
    }
    return false;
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
