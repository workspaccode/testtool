import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../../domain/models/severity.dart';
import '../rule_base.dart';

/// VBY-STATE-001 — File imports a state-management package (bloc, riverpod,
/// provider, get, mobx, redux) **and** still uses `setState` in the same file.
/// Mixing local imperative state with reactive state managers fights the
/// chosen pattern and causes inconsistent rebuilds.
class StateManagementMisuseRule extends DartLintRule {
  @override
  String get id => 'VBY-STATE-001';
  @override
  String get title => 'setState mixed with state-management library';
  @override
  Severity get severity => Severity.medium;
  @override
  String get description =>
      'This file imports a state-management package (Bloc/Cubit, Riverpod, Provider, GetX, MobX, or Redux) but also calls setState(). Mixing approaches makes UI state hard to reason about and re-introduces the rebuild-everything problem the state manager was added to solve.';
  @override
  String? get remediation =>
      'Move the mutable value into the same store as the rest of your state: emit a new state from the Bloc/Cubit, update the StateNotifier/AsyncNotifier in Riverpod, or call setState on the controller in GetX. Reserve setState for truly local UI-only flags (e.g. is-expanded, hover-state) — and even then, prefer a small ValueListenable.';
  @override
  List<String> get references => const [
        'https://bloclibrary.dev/#/faqs?id=when-should-i-use-bloc-over-cubit',
        'https://riverpod.dev/docs/concepts/why_immutability',
      ];

  static const _stateMgrImports = <String>{
    'flutter_bloc', 'bloc', 'package:bloc/',
    'flutter_riverpod', 'hooks_riverpod', 'riverpod',
    'provider', 'package:provider/',
    'get/', 'get.dart',
    'mobx', 'flutter_mobx',
    'redux', 'flutter_redux',
  };

  @override
  void check(CompilationUnit unit, LineInfo lineInfo, String filePath, String source, RuleSink sink) {
    final imports = unit.directives.whereType<ImportDirective>().toList();
    String? mgr;
    for (final i in imports) {
      final uri = i.uri.stringValue ?? '';
      for (final s in _stateMgrImports) {
        if (uri.contains(s)) {
          mgr = uri;
          break;
        }
      }
      if (mgr != null) break;
    }
    if (mgr == null) return;
    unit.accept(_SetStateVisitor(this, lineInfo, filePath, source, sink, mgr));
  }
}

class _SetStateVisitor extends RecursiveAstVisitor<void> {
  _SetStateVisitor(this.rule, this.lineInfo, this.filePath, this.source, this.sink, this.mgr);
  final StateManagementMisuseRule rule;
  final LineInfo lineInfo;
  final String filePath;
  final String source;
  final RuleSink sink;
  final String mgr;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'setState') {
      final start = lineInfo.locate(node.offset);
      final end = lineInfo.locate(node.end);
      sink.emit(RuleFinding(
        ruleId: rule.id,
        title: '${rule.title} (imports `$mgr`)',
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
    super.visitMethodInvocation(node);
  }
}
