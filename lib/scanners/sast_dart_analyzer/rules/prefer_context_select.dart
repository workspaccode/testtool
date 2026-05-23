import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-STATE-004 — Prefer select() over watch() when only one field is needed.
class PreferContextSelectRule extends DartLintRule {
  @override
  String get id => 'VBY-STATE-004';
  @override
  String get title => 'Prefer select over watch for single properties';
  @override
  Severity get severity => Severity.low;
  @override
  String get description =>
      'Using watch() causes the widget to rebuild whenever any property of the watched state/bloc changes. If you only need a single property, using select() (e.g. `context.select((Bloc b) => b.state.prop)`) prevents unnecessary widget rebuilds and improves performance.';
  @override
  String? get remediation =>
      'Replace `watch()` with `select()`: e.g., use `context.select<MyBloc, String>((bloc) => bloc.state.name)` instead of `context.watch<MyBloc>().state.name`.';
  @override
  List<String> get references => const [
        'https://pub.dev/documentation/flutter_bloc/latest/flutter_bloc/BuildContextProvider/select.html',
        'https://riverpod.dev/docs/concepts/select',
      ];

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    unit.accept(_WatchSelectVisitor(this, lineInfo, filePath, source, sink));
  }
}

class _WatchSelectVisitor extends RecursiveAstVisitor<void> {
  _WatchSelectVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink);
  final PreferContextSelectRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'watch') {
      final target = node.target?.toSource() ?? '';
      if (target == 'context' || target == 'ref' || target.isEmpty) {
        var isSingleAccess = false;
        final parent = node.parent;

        if (parent is PropertyAccess) {
          final propName = parent.propertyName.name;
          if (propName == 'state') {
            final grandParent = parent.parent;
            if (grandParent is PropertyAccess || grandParent is PrefixedIdentifier) {
              isSingleAccess = true;
            }
          } else {
            isSingleAccess = true;
          }
        } else if (parent is PrefixedIdentifier) {
          isSingleAccess = true;
        }

        if (isSingleAccess) {
          final start = lineInfo.locate(node.offset);
          final end = lineInfo.locate(node.end);
          sink.emit(RuleFinding(
            ruleId: rule.id,
            title: rule.title,
            description: rule.description,
            severity: rule.severity,
            filePath: filePath,
            startLine: start.line,
            startColumn: start.column,
            endLine: end.line,
            endColumn: end.column,
            snippet: lineInfo.snippet(source, node.offset, node.end),
            remediation: rule.remediation,
            references: rule.references,
          ));
        }
      }
    }
    super.visitMethodInvocation(node);
  }
}
