import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-STG-001 — SharedPreferences used to store strings whose key looks like a
/// secret (token, password, jwt, apikey, refresh, session, pin, …). Use
/// flutter_secure_storage for credentials so they land in Keychain / Keystore.
class InsecureStorageRule extends DartLintRule {
  @override
  String get id => 'VBY-STG-001';
  @override
  String get title => 'Secret stored in SharedPreferences';
  @override
  Severity get severity => Severity.high;
  @override
  String get description =>
      'SharedPreferences plaintext XML/JSON files sit in /data/data/<pkg>/shared_prefs and are readable by anyone with root, adb backup, or a malicious app on rooted devices. Tokens, passwords, and keys must use flutter_secure_storage (Android Keystore / iOS Keychain).';
  @override
  String? get remediation =>
      'Replace `prefs.setString("token", …)` with `await FlutterSecureStorage().write(key: "token", value: …)`. Migrate existing values, then delete the prefs entry.';
  @override
  String? get cweId => 'CWE-312';
  @override
  List<String> get references => const [
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m9-insecure-data-storage',
        'https://pub.dev/packages/flutter_secure_storage',
      ];

  static final _secretKeyRegex = RegExp(
    r'\b(token|jwt|access[_-]?token|refresh[_-]?token|api[_-]?key|secret|password|passwd|pwd|session|pin|credential|auth|bearer)\b',
    caseSensitive: false,
  );

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_StorageVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _StorageVisitor extends RecursiveAstVisitor<void> {
  _StorageVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final InsecureStorageRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (name == 'setString' || name == 'setInt' || name == 'setBool') {
      final firstArg = node.argumentList.arguments.firstOrNull;
      if (firstArg is SimpleStringLiteral &&
          InsecureStorageRule._secretKeyRegex.hasMatch(firstArg.value)) {
        _emit(node, firstArg.value);
      }
    }
    // sqflite openDatabase() with no `password` parameter → flag as info if
    // the path looks like it's for credentials.
    if (name == 'openDatabase') {
      final hasPassword = node.argumentList.arguments.any(
        (a) => a is NamedExpression && a.name.label.name == 'password',
      );
      if (!hasPassword) {
        final firstArg = node.argumentList.arguments.firstOrNull;
        final src = firstArg?.toSource() ?? '';
        if (src.contains('credential') || src.contains('secret') || src.contains('token')) {
          _emitInfo(node, 'Unencrypted sqflite DB with credential-like name. Use sqflcipher.');
        }
      }
    }
    // getExternalStorageDirectory() → flag if assigned to a variable that
    // is then used by a File write. Pragmatic: just flag the call itself.
    if (name == 'getExternalStorageDirectory') {
      _emitInfo(node, 'External storage is world-readable on Android < 10. Use getApplicationDocumentsDirectory() for app-private data.');
    }
    super.visitMethodInvocation(node);
  }

  void _emit(MethodInvocation node, String key) {
    final start = lineInfo.locate(node.offset);
    final end = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: '${rule.title} (key: "$key")',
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

  void _emitInfo(MethodInvocation node, String msg) {
    final start = lineInfo.locate(node.offset);
    final end = lineInfo.locate(node.end);
    sink.emit(RuleFinding(
      ruleId: rule.id,
      title: 'Insecure storage pattern',
      description: msg,
      severity: Severity.medium,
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
