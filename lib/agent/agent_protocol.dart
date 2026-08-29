import 'dart:convert';

/// Parsed agent action. One JSON object per model turn:
///   {"action":"run_tool","tool":"semgrep","args":["--config","auto","{target}"]}
///   {"action":"read_file","path":"lib/main.dart"}
///   {"action":"list_dir","path":"lib"}
///   {"action":"report_findings","findings":[{...}]}
///   {"action":"finish","summary":"..."}
class AgentAction {
  const AgentAction({
    required this.type,
    this.tool,
    this.args,
    this.path,
    this.findings,
    this.summary,
  });

  final String type;
  final String? tool;
  final List<String>? args;
  final String? path;
  final List<Map<String, dynamic>>? findings;
  final String? summary;
}

class AgentProtocol {
  static const maxParseRetries = 2;

  /// Extracts the first balanced JSON object from a model reply. Models
  /// often wrap JSON in prose or code fences — scan for '{', then track
  /// brace depth (string-aware) to find the matching '}'.
  static Map<String, dynamic>? extractJsonObject(String text) {
    final cleaned = text.replaceAll('```json', '').replaceAll('```', '').trim();
    for (
      var start = cleaned.indexOf('{');
      start >= 0;
      start = cleaned.indexOf('{', start + 1)
    ) {
      final end = _matchingBrace(cleaned, start);
      if (end < 0) continue;
      final candidate = cleaned.substring(start, end + 1);
      try {
        final parsed = jsonDecode(candidate);
        if (parsed is Map<String, dynamic>) return parsed;
      } catch (_) {
        // Not valid JSON — keep scanning.
      }
    }
    return null;
  }

  /// Parses a validated JSON map into an [AgentAction], or null when the
  /// action name is unknown.
  static AgentAction? parse(Map<String, dynamic> json) {
    final action = json['action'] as String?;
    if (action == null) return null;
    switch (action) {
      case 'run_tool':
        final tool = json['tool'] as String?;
        if (tool == null || tool.isEmpty) return null;
        var args = <String>[];
        final raw = json['args'];
        if (raw is List) {
          args = raw.map((a) => '$a').toList();
        } else if (raw is String) {
          args = [raw];
        }
        return AgentAction(type: action, tool: tool, args: args);
      case 'read_file':
      case 'list_dir':
        final path = json['path'] as String?;
        if (path == null || path.isEmpty) return null;
        return AgentAction(type: action, path: path);
      case 'report_findings':
        final raw = json['findings'];
        if (raw is! List) return null;
        final findings = <Map<String, dynamic>>[];
        for (final f in raw) {
          if (f is Map<String, dynamic>) findings.add(f);
        }
        if (findings.isEmpty) return null;
        return AgentAction(type: action, findings: findings);
      case 'finish':
        return AgentAction(
          type: action,
          summary: json['summary'] as String? ?? '',
        );
      default:
        return null;
    }
  }

  /// Finds the index of the '}' matching the '{' at [start], skipping
  /// braces inside JSON strings. -1 when unbalanced.
  static int _matchingBrace(String s, int start) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var i = start; i < s.length; i++) {
      final c = s[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (c == r'\') {
          escaped = true;
        } else if (c == '"') {
          inString = false;
        }
        continue;
      }
      if (c == '"') {
        inString = true;
      } else if (c == '{') {
        depth++;
      } else if (c == '}') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return -1;
  }
}
