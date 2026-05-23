import 'package:analyzer/dart/ast/ast.dart';

import '../../domain/models/severity.dart';

class RuleFinding {
  const RuleFinding({
    required this.ruleId,
    required this.title,
    required this.description,
    required this.severity,
    required this.filePath,
    required this.startLine,
    required this.startColumn,
    required this.endLine,
    required this.endColumn,
    this.snippet,
    this.remediation,
    this.cweId,
    this.references = const [],
  });

  final String ruleId;
  final String title;
  final String description;
  final Severity severity;
  final String filePath;
  final int startLine;
  final int startColumn;
  final int endLine;
  final int endColumn;
  final String? snippet;
  final String? remediation;
  final String? cweId;
  final List<String> references;
}

class RuleSink {
  final List<RuleFinding> findings = [];
  void emit(RuleFinding f) => findings.add(f);
}

abstract class DartLintRule {
  String get id;
  String get title;
  Severity get severity;
  String get description;
  String? get remediation => null;
  String? get cweId => null;
  List<String> get references => const [];

  void check(
    CompilationUnit unit,
    LineInfo lineInfo,
    String filePath,
    String source,
    RuleSink sink,
  );

  void finalize(RuleSink sink) {}
}

class LineInfo {
  LineInfo(this._lineStarts);
  final List<int> _lineStarts;

  factory LineInfo.fromSource(String source) {
    final starts = <int>[0];
    for (var i = 0; i < source.length; i++) {
      if (source.codeUnitAt(i) == 0x0A) starts.add(i + 1);
    }
    return LineInfo(starts);
  }

  ({int line, int column}) locate(int offset) {
    var lo = 0, hi = _lineStarts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_lineStarts[mid] <= offset) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return (line: lo + 1, column: offset - _lineStarts[lo] + 1);
  }

  String? snippet(String source, int startOffset, int endOffset) {
    if (startOffset < 0 || endOffset > source.length) return null;
    final loc = locate(startOffset);
    final lineStart = _lineStarts[loc.line - 1];
    final lineEnd = loc.line < _lineStarts.length
        ? _lineStarts[loc.line] - 1
        : source.length;
    return source.substring(lineStart, lineEnd);
  }
}
