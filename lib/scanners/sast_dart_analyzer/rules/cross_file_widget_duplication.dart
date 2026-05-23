import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

class _WidgetOccurrence {
  _WidgetOccurrence({
    required this.className,
    required this.filePath,
    required this.offset,
    required this.end,
    required this.lineInfo,
    required this.source,
  });

  final String className;
  final String filePath;
  final int offset;
  final int end;
  final LineInfo lineInfo;
  final String source;
}

/// VBY-PERF-003 — Scan for structurally identical widgets defined across 3+ files.
class CrossFileWidgetDuplicationRule extends DartLintRule {
  @override
  String get id => 'VBY-PERF-003';
  @override
  String get title => 'Cross-file duplicate widget';
  @override
  Severity get severity => Severity.low;
  @override
  String get description =>
      'This widget is structurally identical (same properties and same build body) to widgets defined in other files. Defining the same widget implementation in multiple files creates code duplication and increases maintenance overhead.';
  @override
  String? get remediation =>
      'Extract this widget into a shared component file and import it where needed.';
  @override
  List<String> get references => const [
        'https://docs.flutter.dev/perf/best-practices#minimize-the-amount-of-work-in-build-methods',
      ];

  // Maps signature string to the list of widget occurrences.
  final Map<String, List<_WidgetOccurrence>> _occurrences = {};

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_CrossFileVisitor(_occurrences, filePath, source, lineInfo));
  }

  @override
  void finalize(RuleSink sink) {
    _occurrences.forEach((signature, occurrences) {
      // Find unique file paths for this signature
      final files = occurrences.map((o) => o.filePath).toSet();
      if (files.length >= 3) {
        // Report a finding for each occurrence
        for (final occ in occurrences) {
          final start = occ.lineInfo.locate(occ.offset);
          final end = occ.lineInfo.locate(occ.end);

          // Get other files for context
          final otherFiles = files.where((f) => f != occ.filePath).toList()..sort();

          sink.emit(RuleFinding(
            ruleId: id,
            title: '$title (${occ.className})',
            description: '$description\nIdentical widget definition found in these files:\n' +
                otherFiles.map((f) => '  - $f').join('\n'),
            severity: severity,
            filePath: occ.filePath,
            startLine: start.line,
            startColumn: start.column,
            endLine: end.line,
            endColumn: end.column,
            snippet: occ.lineInfo.snippet(occ.source, occ.offset, occ.end),
            remediation: remediation,
            references: references,
          ));
        }
      }
    });

    // Clear state for the next scan run
    _occurrences.clear();
  }
}

class _CrossFileVisitor extends RecursiveAstVisitor<void> {
  _CrossFileVisitor(this.occurrences, this.filePath, this.source, this.lineInfo);
  final Map<String, List<_WidgetOccurrence>> occurrences;
  final String filePath;
  final String source;
  final LineInfo lineInfo;

  static const _widgetClasses = <String>{
    'StatelessWidget', 'StatefulWidget', 'ConsumerWidget',
    'HookWidget', 'HookConsumerWidget'
  };

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final extendsClause = node.extendsClause;
    if (extendsClause != null) {
      final superName = extendsClause.superclass.name2.lexeme;
      if (_widgetClasses.contains(superName)) {
        // Extract properties (fields)
        final props = <String>[];
        for (final member in node.members) {
          if (member is FieldDeclaration) {
            final type = member.fields.type?.toSource() ?? '';
            for (final variable in member.fields.variables) {
              props.add('$type ${variable.name.lexeme}');
            }
          }
        }
        props.sort();
        final propSig = props.join(',');

        // Find build method body
        MethodDeclaration? buildMethod;
        for (final member in node.members) {
          if (member is MethodDeclaration && member.name.lexeme == 'build') {
            buildMethod = member;
            break;
          }
        }

        if (buildMethod != null) {
          final bodySrc = buildMethod.body.toSource();
          // Normalize (remove whitespace, comments)
          var normalizedBody = bodySrc.replaceAll(RegExp(r'//.*'), '');
          normalizedBody = normalizedBody.replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '');
          normalizedBody = normalizedBody.replaceAll(RegExp(r'\s+'), '');

          // Skip extremely short/boilerplate builds
          if (normalizedBody.length >= 40) {
            final signature = '$propSig|$normalizedBody';
            occurrences.putIfAbsent(signature, () => []).add(_WidgetOccurrence(
                  className: node.name.lexeme,
                  filePath: filePath,
                  offset: node.offset,
                  end: node.end,
                  lineInfo: lineInfo,
                  source: source,
                ));
          }
        }
      }
    }
    super.visitClassDeclaration(node);
  }
}
