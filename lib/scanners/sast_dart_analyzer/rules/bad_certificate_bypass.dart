import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-SEC-013 — Detects `badCertificateCallback` returning `true` unconditionally.
/// Returning `true` in `badCertificateCallback` accepts ANY self-signed, invalid,
/// or malicious certificate, effectively disabling SSL/TLS protection and allowing
/// Man-In-The-Middle (MITM) attacks on HTTPS traffic.
class BadCertificateBypassRule extends DartLintRule {
  @override
  String get id => 'VBY-SEC-013';

  @override
  String get title => 'SSL/TLS Bad Certificate Callback Bypass';

  @override
  Severity get severity => Severity.critical;

  @override
  String get description =>
      'HttpClient.badCertificateCallback or Dio badCertificateCallback is '
      'configured to return `true` unconditionally. This disables TLS certificate '
      'validation completely, allowing attackers on the local network (Wi-Fi, MITM) '
      'to intercept and tamper with all HTTPS traffic and auth tokens.';

  @override
  String? get remediation =>
      'Remove `badCertificateCallback` in production builds. If testing against a '
      'local dev server, wrap the callback in `if (kDebugMode)` or pin the exact '
      'expected certificate fingerprint.';

  @override
  String? get cweId => 'CWE-295';

  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/295.html',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m3-insecure-communication',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_BypassVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _BypassVisitor extends RecursiveAstVisitor<void> {
  _BypassVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);

  final BadCertificateBypassRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final left = node.leftHandSide.toSource();
    if (left.contains('badCertificateCallback') || left.contains('onBadCertificate')) {
      final right = node.rightHandSide;
      if (_returnsTrueAlways(right)) {
        _emit(node);
      }
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (name == 'badCertificateCallback' || name == 'onBadCertificate') {
      for (final arg in node.argumentList.arguments) {
        if (_returnsTrueAlways(arg)) {
          _emit(node);
          break;
        }
      }
    }
    super.visitMethodInvocation(node);
  }

  bool _returnsTrueAlways(AstNode node) {
    if (node is FunctionExpression) {
      final body = node.body;
      if (body is ExpressionFunctionBody && body.expression is BooleanLiteral) {
        return (body.expression as BooleanLiteral).value == true;
      }
      if (body is BlockFunctionBody) {
        final stmts = body.block.statements;
        for (final stmt in stmts) {
          if (stmt is ReturnStatement && stmt.expression is BooleanLiteral) {
            if ((stmt.expression as BooleanLiteral).value == true) return true;
          }
        }
      }
    }
    return false;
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
