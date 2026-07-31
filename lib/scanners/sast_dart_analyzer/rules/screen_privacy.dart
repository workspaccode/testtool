import 'package:analyzer/dart/ast/ast.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-SEC-012 — Screen privacy & background preview leak detection.
/// Checks if the app imports `secure_application` or uses window security flags
/// to prevent screenshotting or exposing sensitive content in the OS app switcher.
class ScreenPrivacyRule extends DartLintRule {
  @override
  String get id => 'VBY-SEC-012';

  @override
  String get title => 'No Screen Privacy / Screenshot Protection';

  @override
  Severity get severity => Severity.info;

  @override
  String get description =>
      'No screen privacy package (e.g. `secure_application`) or native `FLAG_SECURE` '
      'usage was detected. Apps displaying sensitive authentication data, payment details, '
      'or personal info should obscure their preview when sent to the background or '
      'prevent unauthorized screenshots.';

  @override
  String? get remediation =>
      'Use `package:secure_application` to automatically blur/lock the UI when '
      'the app is minimized or backgrounded (supports Android, iOS, and Desktop).';

  @override
  List<String> get references => const [
        'https://pub.dev/packages/secure_application',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m9-insecure-data-storage',
      ];

  static bool _hasPrivacyImport = false;
  static bool _checkedAnyFile = false;

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    _checkedAnyFile = true;
    for (final directive in unit.directives) {
      if (directive is ImportDirective) {
        final uri = directive.uri.stringValue ?? '';
        if (uri.contains('package:secure_application/') ||
            uri.contains('package:flutter_windowmanager/')) {
          _hasPrivacyImport = true;
          return;
        }
      }
    }
  }

  @override
  void finalize(RuleSink sink) {
    if (_checkedAnyFile && !_hasPrivacyImport) {
      sink.emit(RuleFinding(
        ruleId: id,
        title: title,
        description: description,
        severity: severity,
        filePath: 'lib/main.dart',
        startLine: 1,
        startColumn: 1,
        endLine: 1,
        endColumn: 1,
        remediation: remediation,
        references: references,
      ));
    }
    _hasPrivacyImport = false;
    _checkedAnyFile = false;
  }
}
