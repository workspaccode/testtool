import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class WeakCryptoRule extends DartLintRule {
  @override
  String get id => 'VBY-CRYPTO-002';
  @override
  String get title => 'Weak or broken cryptographic algorithm';
  @override
  Severity get severity => Severity.high;
  @override
  String get description =>
      'Use of MD5, SHA-1, DES, RC4, or AES/ECB. These are broken (collisions, deterministic ciphertext, or trivially brute-forced).';
  @override
  String? get remediation =>
      'Use SHA-256/SHA-512 for hashing, HMAC-SHA-256 for MAC, AES-GCM (with unique IV) for encryption.';
  @override
  String? get cweId => 'CWE-327';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/327.html',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m10-insufficient-cryptography',
      ];

  static final _algoLiteral = RegExp(
    r'\b(MD5|SHA-?1|DES|3DES|RC4|AES/ECB|ECB/PKCS5|MD2|MD4)\b',
    caseSensitive: false,
  );

  static const _weakConstructors = {'Md5', 'Sha1'};

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_Visitor(this, lineInfo, filePath, source, sink));
  }
}

class _Visitor extends RecursiveAstVisitor<void> {
  _Visitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final WeakCryptoRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    if (WeakCryptoRule._algoLiteral.hasMatch(node.value)) {
      _emit(node.offset, node.end, node.value);
    }
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type.toSource();
    if (WeakCryptoRule._weakConstructors.contains(type)) {
      _emit(node.offset, node.end, type);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target?.toSource();
    if (target == 'md5' || target == 'sha1') {
      _emit(node.offset, node.end, target!);
    }
    if (node.methodName.name == 'getInstance' && node.argumentList.arguments.isNotEmpty) {
      final arg = node.argumentList.arguments.first;
      if (arg is SimpleStringLiteral && WeakCryptoRule._algoLiteral.hasMatch(arg.value)) {
        _emit(node.offset, node.end, arg.value);
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    final s = node.toSource();
    if (s == 'crypto.md5' || s == 'crypto.sha1') {
      _emit(node.offset, node.end, s);
    }
    super.visitPrefixedIdentifier(node);
  }

  void _emit(int offset, int end, String matched) {
    final start = lineInfo.locate(offset);
    final last = lineInfo.locate(end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: '${rule.title} ($matched)',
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
