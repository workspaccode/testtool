import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-PERF-002 — Identical widget subtrees repeated inline 3+ times in the
/// same file. Extract to a reusable widget or builder.
class WidgetDuplicationRule extends DartLintRule {
  @override
  String get id => 'VBY-PERF-002';
  @override
  String get title => 'Repeated widget subtree';
  @override
  Severity get severity => Severity.low;
  @override
  String get description =>
      'A widget construction expression with the same source (length ≥ 40 chars) appears 3 or more times in this file. Repeated UI fragments are easy to forget when updating one. Extract a reusable widget.';
  @override
  String? get remediation =>
      'Create a small `class MyButton extends StatelessWidget` or a private helper function `_buildButton(label)` and call it from each site. Bonus: makes the widget testable in isolation.';
  @override
  List<String> get references => const [
        'https://docs.flutter.dev/perf/best-practices#minimize-the-amount-of-work-in-build-methods',
      ];

  // Widget types we care about (ignore primitives like SizedBox).
  static const _interesting = <String>{
    'ElevatedButton', 'TextButton', 'OutlinedButton', 'FilledButton',
    'IconButton', 'FloatingActionButton', 'Card', 'ListTile',
    'AppBar', 'BottomNavigationBar', 'TabBar', 'Drawer',
    'AlertDialog', 'SnackBar',
  };

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    final occurrences = <String, List<int>>{};
    unit.accept(_DupCollector(occurrences));
    occurrences.forEach((sig, offsets) {
      if (offsets.length >= 3) {
        // Report only at the first occurrence to avoid noise.
        final offset = offsets.first;
        final start = lineInfo.locate(offset);
        final end = lineInfo.locate(offset + sig.length.clamp(0, 100));
        sink.emit(RuleFinding(
          ruleId: id,
          title: '$title (${offsets.length} copies)',
          description: '$description\nDuplicate signature: `${sig.substring(0, sig.length.clamp(0, 80))}…`',
          severity: severity,
          filePath: filePath,
          startLine: start.line,
          startColumn: start.column,
          endLine: end.line,
          endColumn: end.column,
          snippet: lineInfo.snippet(source, offset, offset + 60),
          remediation: remediation,
          references: references,
        ));
      }
    });
  }
}

class _DupCollector extends RecursiveAstVisitor<void> {
  _DupCollector(this.occurrences);
  final Map<String, List<int>> occurrences;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    String typeName;
    try {
      typeName = node.constructorName.type.name2.lexeme;
    } catch (_) {
      typeName = node.constructorName.type.toSource().split(RegExp(r'[<\s.(]')).first;
    }
    if (WidgetDuplicationRule._interesting.contains(typeName)) {
      final src = node.toSource();
      // Normalize whitespace to detect copies with cosmetic diffs.
      final sig = src.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (sig.length >= 40) {
        occurrences.putIfAbsent(sig, () => []).add(node.offset);
      }
    }
    super.visitInstanceCreationExpression(node);
  }
}
