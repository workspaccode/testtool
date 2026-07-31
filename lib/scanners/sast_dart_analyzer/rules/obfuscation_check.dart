import 'dart:io';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-BUILD-001 — Checks if release builds use `--obfuscate` and `--split-debug-info`.
/// Without code obfuscation, reverse engineering tools (JADX, Ghidra, darter)
/// can easily decompile Flutter apps and reconstruct symbol names, class names,
/// and API endpoint strings.
class ObfuscationCheckRule extends DartLintRule {
  @override
  String get id => 'VBY-BUILD-001';

  @override
  String get title => 'Missing Code Obfuscation in Build Config';

  @override
  Severity get severity => Severity.medium;

  @override
  String get description =>
      'No `--obfuscate` flag was detected in build scripts or GitHub workflows. '
      'Flutter binaries built without obfuscation leave function names, class '
      'names, and internal symbol tables readable to reverse-engineers.';

  @override
  String? get remediation =>
      'Build release binaries with obfuscation flags:\n'
      '`flutter build apk --obfuscate --split-debug-info=/<symbols-path>`\n'
      'Store symbol mapping files in a secure location for crash symbolication.';

  @override
  List<String> get references => const [
        'https://docs.flutter.dev/deployment/obfuscate',
        'https://owasp.org/www-project-mobile-top-10/2023-risks/m7-insufficient-binary-protections',
      ];

  static bool _hasCheckedBuildScripts = false;
  static bool _foundObfuscateFlag = false;

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    if (_hasCheckedBuildScripts) return;
    _hasCheckedBuildScripts = true;

    // Scan project directory for build scripts or CI configs
    final rootDir = Directory(p.dirname(filePath));
    final buildScriptCandidates = [
      p.join(rootDir.path, '.github', 'workflows'),
      p.join(rootDir.path, 'scripts'),
      p.join(rootDir.path, 'build.sh'),
      p.join(rootDir.path, 'Makefile'),
      p.join(rootDir.path, 'fastlane'),
    ];

    for (final candidatePath in buildScriptCandidates) {
      final entityType = FileSystemEntity.typeSync(candidatePath);
      if (entityType == FileSystemEntityType.file) {
        _scanFile(File(candidatePath));
      } else if (entityType == FileSystemEntityType.directory) {
        for (final file in Directory(candidatePath).listSync(recursive: true).whereType<File>()) {
          _scanFile(file);
        }
      }
    }
  }

  void _scanFile(File file) {
    try {
      final content = file.readAsStringSync();
      if (content.contains('--obfuscate') && content.contains('--split-debug-info')) {
        _foundObfuscateFlag = true;
      }
    } catch (_) {}
  }

  @override
  void finalize(RuleSink sink) {
    if (!_foundObfuscateFlag && _hasCheckedBuildScripts) {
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
    _hasCheckedBuildScripts = false;
    _foundObfuscateFlag = false;
  }
}
