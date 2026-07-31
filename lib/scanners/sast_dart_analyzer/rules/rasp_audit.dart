import 'package:analyzer/dart/ast/ast.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-RASP-001 — Audits Flutter app for Runtime Application Self-Protection (RASP).
/// Checks if the app implements root/jailbreak detection, Frida/debugger checks,
/// or tamper prevention using packages like `freerasp`, `safe_device`, or `device_safety_info`.
class RaspAuditRule extends DartLintRule {
  @override
  String get id => 'VBY-RASP-001';

  @override
  String get title => 'Missing RASP / Root & Jailbreak Protection';

  @override
  Severity get severity => Severity.info;

  @override
  String get description =>
      'No RASP (Runtime Application Self-Protection) package or root/jailbreak '
      'detection mechanism was detected in the project. High-security apps '
      '(fintech, healthcare, enterprise) should inspect runtime integrity '
      'to prevent Frida dynamic hooking, debugger attachment, and rooted execution.';

  @override
  String? get remediation =>
      'Add `freerasp` (recommended full RASP SDK) or `safe_device` to `pubspec.yaml` '
      'and attach threat listener callbacks to terminate sensitive sessions if '
      'a compromised environment or active debugger is detected.';

  @override
  List<String> get references => const [
        'https://pub.dev/packages/freerasp',
        'https://pub.dev/packages/safe_device',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m8-insufficient-code-tampering-controls',
      ];

  static bool _hasRaspImport = false;
  static bool _checkedAnyFile = false;

  static const _raspPackages = {
    'freerasp',
    'safe_device',
    'device_safety_info',
    'flutter_root_jailbreak_checker',
    'root_checker',
    'trust_fall',
  };

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    _checkedAnyFile = true;
    for (final directive in unit.directives) {
      if (directive is ImportDirective) {
        final uri = directive.uri.stringValue ?? '';
        for (final pkg in _raspPackages) {
          if (uri.contains('package:$pkg/')) {
            _hasRaspImport = true;
            return;
          }
        }
      }
    }
  }

  @override
  void finalize(RuleSink sink) {
    if (_checkedAnyFile && !_hasRaspImport) {
      sink.emit(RuleFinding(
        ruleId: id,
        title: title,
        description: description,
        severity: severity,
        filePath: 'pubspec.yaml',
        startLine: 1,
        startColumn: 1,
        endLine: 1,
        endColumn: 1,
        remediation: remediation,
        references: references,
      ));
    }
    // Reset state for next scan
    _hasRaspImport = false;
    _checkedAnyFile = false;
  }
}
