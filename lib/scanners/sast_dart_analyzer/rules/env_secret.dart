import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-SEC-011 — Detects `Platform.environment['SECRET_KEY']` or
/// `String.fromEnvironment('API_KEY')` used inline without validation.
/// While env vars are better than hardcoding, reading them at runtime
/// in client-side Flutter code is a common anti-pattern since they
/// won't be available on mobile devices.
class EnvSecretRule extends DartLintRule {
  @override
  String get id => 'VBY-SEC-011';
  @override
  String get title => 'Environment variable used for secret in client code';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'Platform.environment or String.fromEnvironment is used to read '
      'a secret-like key. On mobile/desktop, env vars set at build time '
      'via --dart-define are compiled into the binary and extractable by '
      'decompiling. Runtime env vars are unavailable on mobile entirely.';
  @override
  String? get remediation =>
      'Use a backend-issued token instead. If the key is needed at build '
      'time, ensure the binary is obfuscated (--obfuscate --split-debug-info) '
      'and the key has limited scope (read-only, rate-limited).';
  @override
  String? get cweId => 'CWE-798';
  @override
  List<String> get references => const [
        'https://cwe.mitre.org/data/definitions/798.html',
        'https://dart.dev/guides/environment-declarations',
      ];

  static final _secretKeyPattern = RegExp(
    r'\b(secret|api[_-]?key|token|password|private[_-]?key|auth|credential|stripe|firebase)\b',
    caseSensitive: false,
  );

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath,
      String source, RuleSink sink) {
    unit.accept(_EnvVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _EnvVisitor extends RecursiveAstVisitor<void> {
  _EnvVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final EnvSecretRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    // String.fromEnvironment('API_KEY')
    if (name == 'fromEnvironment') {
      final firstArg = node.argumentList.arguments.firstOrNull;
      if (firstArg is SimpleStringLiteral &&
          EnvSecretRule._secretKeyPattern.hasMatch(firstArg.value)) {
        _emit(node, firstArg.value);
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    // Platform.environment['SECRET']
    final target = node.target;
    if (target is PrefixedIdentifier &&
        target.identifier.name == 'environment') {
      final index = node.index;
      if (index is SimpleStringLiteral &&
          EnvSecretRule._secretKeyPattern.hasMatch(index.value)) {
        _emit(node, index.value);
      }
    }
    if (target is PropertyAccess &&
        target.propertyName.name == 'environment') {
      final index = node.index;
      if (index is SimpleStringLiteral &&
          EnvSecretRule._secretKeyPattern.hasMatch(index.value)) {
        _emit(node, index.value);
      }
    }
    super.visitIndexExpression(node);
  }

  void _emit(AstNode node, String envKey) {
    final start = lineInfo.locate(node.offset);
    final end = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: '${rule.title} (key: "$envKey")',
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
