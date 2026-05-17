import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-WIFI-001 — Insecure WiFi / socket usage:
///  - `RawDatagramSocket.bind` (UDP) with no encryption
///  - hardcoded SSID + password literals
///  - `Socket.connect` on plaintext port (23, 21, 80) without TLS
class WifiSecurityRule extends DartLintRule {
  @override
  String get id => 'VBY-WIFI-001';
  @override
  String get title => 'Insecure WiFi / socket usage';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'Plaintext sockets, UDP without payload encryption, and hardcoded WiFi credentials expose users to traffic interception, credential theft, and rogue-AP attacks.';
  @override
  String? get remediation =>
      'Use SecureSocket / TLS for all socket connections. Never embed SSID + password in source — request via UX or use WifiNetworkSpecifier (Android 10+) for provisioning.';
  @override
  String? get cweId => 'CWE-319';
  @override
  List<String> get references => const [
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m5-insecure-communication',
      ];

  static final _ssidPattern = RegExp(r'\b(ssid|psk|wifi[_-]?password)\b', caseSensitive: false);

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_WifiVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _WifiVisitor extends RecursiveAstVisitor<void> {
  _WifiVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final WifiSecurityRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    // Plain Socket.connect → suggest SecureSocket
    if (name == 'connect' && node.target?.toSource() == 'Socket') {
      _emit(node, 'Use SecureSocket.connect instead of Socket.connect for TLS.');
    }
    // RawDatagramSocket.bind — UDP needs app-level encryption
    if (name == 'bind' && (node.target?.toSource() == 'RawDatagramSocket' || node.target?.toSource() == 'RawSocket')) {
      _emit(node, 'UDP/raw socket bound — payload must be encrypted at the app layer.');
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final name = node.name.lexeme;
    if (WifiSecurityRule._ssidPattern.hasMatch(name)) {
      final init = node.initializer;
      if (init is SimpleStringLiteral && init.value.length >= 4) {
        _emit(node, 'Hardcoded WiFi credential literal — move to secure storage or runtime input.');
      }
    }
    super.visitVariableDeclaration(node);
  }

  void _emit(AstNode node, String msg) {
    final start = lineInfo.locate(node.offset);
    final end = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: rule.title,
      description: msg,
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
