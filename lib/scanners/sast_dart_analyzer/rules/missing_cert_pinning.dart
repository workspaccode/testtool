import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-NET-003 — `Dio()` / `HttpClient()` / `http.Client()` created with no
/// certificate pinning interceptor. Mobile apps shipping a fixed backend
/// should pin the leaf or intermediate cert to defeat MITM via rogue CA.
class MissingCertPinningRule extends DartLintRule {
  @override
  String get id => 'VBY-NET-003';
  @override
  String get title => 'HTTP client without certificate pinning';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'Mobile apps that talk to a known backend should pin the certificate (leaf, intermediate, or SPKI hash). Without pinning, an attacker with a rogue CA, compromised device, or installed root cert can intercept and modify TLS traffic.';
  @override
  String? get remediation =>
      'For Dio: add a CertificatePinningInterceptor or override `httpClientAdapter` with a custom badCertificateCallback that compares SHA-256 of the leaf cert. Or use the `http_certificate_pinning` / `dio_certificate_pinning` package.';
  @override
  String? get cweId => 'CWE-295';
  @override
  List<String> get references => const [
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m5-insecure-communication',
        'https://pub.dev/packages/dio_certificate_pinning',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    // File-level heuristic: presence of `CertificatePinning`, `pinning`, or
    // `sha256Fingerprint` anywhere in the source suppresses the rule.
    final lower = source.toLowerCase();
    if (lower.contains('certificatepinning') ||
        lower.contains('pinning') ||
        lower.contains('sha256fingerprint') ||
        lower.contains('badcertificatecallback')) {
      return;
    }
    unit.accept(_PinningVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _PinningVisitor extends RecursiveAstVisitor<void> {
  _PinningVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final MissingCertPinningRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  static const _flaggedClients = {'Dio', 'HttpClient', 'IOClient'};

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    String typeName;
    try {
      typeName = node.constructorName.type.name2.lexeme;
    } catch (_) {
      typeName = node.constructorName.type.toSource().split(RegExp(r'[<\s.(]')).first;
    }
    if (_flaggedClients.contains(typeName)) {
      _emit(node, typeName);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    // Without resolution, `Dio()` parses as MethodInvocation with null target.
    if (node.target == null && _flaggedClients.contains(node.methodName.name)) {
      _emit(node, node.methodName.name);
    }
    super.visitMethodInvocation(node);
  }

  void _emit(AstNode node, String which) {
    final start = lineInfo.locate(node.offset);
    final end = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: '${rule.title} ($which)',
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
