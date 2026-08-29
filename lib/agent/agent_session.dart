import 'dart:async';

import '../domain/models/vulnerability.dart';
import '../services/ai/ai_models.dart';
import '../services/ai/ai_provider.dart';
import 'agent_protocol.dart';
import 'agent_tools.dart';
import 'tool_inventory.dart';

/// What one agent should focus on.
class AgentTask {
  const AgentTask({
    required this.id,
    required this.focus,
    required this.brief,
    this.category = 'general',
  });

  /// e.g. `agent-<runId>-sast` — the chat/lane id for this agent.
  final String id;

  /// Short lane label, e.g. 'SAST'.
  final String focus;

  /// Mission briefing for this agent.
  final String brief;
  final String category;
}

/// Typed events streamed to the UI per agent.
sealed class AgentEvent {
  const AgentEvent({required this.agentId});
  final String agentId;
}

class AgentStarted extends AgentEvent {
  const AgentStarted({required super.agentId, required this.focus});
  final String focus;
}

class AgentThinking extends AgentEvent {
  const AgentThinking({required super.agentId, required this.chunk});
  final String chunk;
}

class AgentToolCall extends AgentEvent {
  const AgentToolCall({
    required super.agentId,
    required this.tool,
    required this.args,
  });
  final String tool;
  final List<String> args;
}

class AgentToolResult extends AgentEvent {
  const AgentToolResult({
    required super.agentId,
    required this.excerpt,
    required this.ok,
  });
  final String excerpt;
  final bool ok;
}

class AgentFinding extends AgentEvent {
  const AgentFinding({required super.agentId, required this.summary});
  final String summary;
}

class AgentFinished extends AgentEvent {
  const AgentFinished({required super.agentId, required this.summary});
  final String summary;
}

class AgentFailed extends AgentEvent {
  const AgentFailed({required super.agentId, required this.error});
  final String error;
}

/// A single agent loop: model turn → parse JSON action → dispatch →
/// observation → repeat, until `finish` or the turn cap.
class AgentSession {
  AgentSession({
    required this.provider,
    required this.task,
    required this.inventory,
    required this.dispatcher,
    this.maxTurns = 25,
  });

  final AiProvider provider;
  final AgentTask task;
  final ToolInventory inventory;
  final AgentToolDispatcher dispatcher;
  final int maxTurns;

  /// Vulnerabilities accepted via report_findings, in report order.
  final List<Vulnerability> reportedFindings = [];

  Stream<AgentEvent> run() async* {
    final history = <ChatMessage>[];
    final messages = <ChatMessage>[ChatMessage.system(_systemPrompt())];

    yield AgentStarted(agentId: task.id, focus: task.focus);

    for (var turn = 0; turn < maxTurns; turn++) {
      // Model turn (accumulated without emitting every chunk).
      final reply = StringBuffer();
      try {
        await for (final chunk in provider.streamMessage(
          AiRequest(
            messages: [...messages, ...history],
            model: provider.config.model,
            temperature: 0.2,
          ),
        )) {
          reply.write(chunk);
        }
      } catch (e) {
        yield AgentFailed(agentId: task.id, error: 'model error: $e');
        return;
      }
      final text = reply.toString();
      if (text.trim().isEmpty) {
        yield AgentFailed(agentId: task.id, error: 'empty model reply');
        return;
      }

      history.add(ChatMessage.assistant(text));

      // Parse action with bounded retries.
      Map<String, dynamic>? json;
      var parseRetries = 0;
      while (json == null && parseRetries < AgentProtocol.maxParseRetries) {
        json = AgentProtocol.extractJsonObject(text);
        if (json != null) break;
        parseRetries++;
        history.add(
          ChatMessage.user(
            'Your last reply was not a single valid JSON action object. '
            'Reply with ONLY the JSON object, no prose.',
          ),
        );
        // One corrective round-trip.
        final fix = StringBuffer();
        try {
          await for (final chunk in provider.streamMessage(
            AiRequest(
              messages: [...messages, ...history],
              model: provider.config.model,
              temperature: 0.2,
            ),
          )) {
            fix.write(chunk);
          }
        } catch (e) {
          yield AgentFailed(agentId: task.id, error: 'model error: $e');
          return;
        }
        history.add(ChatMessage.assistant(fix.toString()));
        json = AgentProtocol.extractJsonObject(fix.toString());
      }

      final action = json != null ? AgentProtocol.parse(json) : null;
      if (action == null) {
        yield AgentFailed(
          agentId: task.id,
          error: 'could not parse a valid action from model reply',
        );
        return;
      }

      switch (action.type) {
        case 'finish':
          yield AgentFinished(agentId: task.id, summary: action.summary ?? '');
          return;
        case 'report_findings':
        case 'run_tool':
        case 'read_file':
        case 'list_dir':
          if (action.type == 'run_tool') {
            yield AgentToolCall(
              agentId: task.id,
              tool: action.tool!,
              args: action.args ?? const [],
            );
          }
          final exec = await dispatcher.dispatch(action);
          if (action.type == 'run_tool') {
            yield AgentToolResult(
              agentId: task.id,
              excerpt: _firstLines(exec.observation, 5),
              ok: exec.ok,
            );
          }
          if (exec.findings.isNotEmpty) {
            reportedFindings.addAll(exec.findings);
            for (final f in exec.findings) {
              yield AgentFinding(agentId: task.id, summary: f.title);
            }
          }
          history.add(ChatMessage.user('OBSERVATION:\n${exec.observation}'));
        default:
          history.add(
            ChatMessage.user('Unknown action. Reply with a valid JSON action.'),
          );
      }
    }

    yield AgentFinished(
      agentId: task.id,
      summary: 'turn limit reached ($maxTurns)',
    );
  }

  String _systemPrompt() =>
      '''
You are an autonomous security scanning agent ("${task.focus}") inside Secureapps.
Mission: ${task.brief}

$inventoryText

PROTOCOL — every reply MUST be exactly one JSON object, no prose, no markdown fences:
{"action":"run_tool","tool":"<binary>","args":["...","{target}"]}   Run a whitelisted CLI tool.
{"action":"read_file","path":"relative/path.dart"}                  Read a file inside the target.
{"action":"list_dir","path":"relative/dir"}                        List a directory inside the target.
{"action":"report_findings","findings":[{...}]}                   Submit validated findings.
{"action":"finish","summary":"..."}                                 Done — final summary.

Findings schema (report_findings items):
{"ruleId":"AGENT-XXX","title":"...","description":"...","severity":"critical|high|medium|low|info","category":"sca|sast|mast|dast|uiux|runtime|host","remedation":"...","location":{"filePath":"...","startLine":1},"references":["url"],"cveId":"...","cweId":"...","cvssScore":7.5}

Rules:
- Only use tools from the inventory above. Substituting {target} in args is allowed.
- Verify each finding against actual tool output or file content before reporting it. No speculation.
- Report findings as soon as confirmed (multiple report_findings calls allowed), then finish.
- If a tool fails or is unavailable, adapt: use another tool or finish with what you have.
- {target} expands to the scan target path; {workDir} to the working directory.
''';

  late final String inventoryText = inventory.describe();

  static String _firstLines(String s, int n) =>
      s.split('\n').take(n).join('\n');
}
