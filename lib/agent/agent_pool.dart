import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/paths.dart';
import '../domain/models/scan_result.dart';
import '../domain/models/scan_target.dart';
import '../domain/models/severity.dart';
import '../domain/models/vulnerability.dart';
import '../services/ai/ai_service.dart';
import 'agent_config.dart';
import 'agent_session.dart';
import 'agent_tools.dart';
import 'tool_inventory.dart';

/// One agent lane's live state for the UI.
class AgentLaneState {
  const AgentLaneState({
    required this.id,
    required this.focus,
    this.status = AgentLaneStatus.planning,
    this.currentTool,
    this.turns = 0,
    this.findings = 0,
    this.summary,
    this.error,
  });

  final String id;
  final String focus;
  final AgentLaneStatus status;
  final String? currentTool;
  final int turns;
  final int findings;
  final String? summary;
  final String? error;
}

enum AgentLaneStatus { planning, runningTool, done, failed }

/// Merged run state exposed to the UI.
class AgentRunState {
  const AgentRunState({
    required this.runId,
    required this.lanes,
    required this.log,
    this.running = false,
  });

  final String runId;
  final List<AgentLaneState> lanes;
  final List<String> log;
  final bool running;
}

/// Fan-out: category agents run concurrently, findings merged into one
/// ScanResult so the existing results/inspector screens render agent output
/// natively.
class AgentPool {
  AgentPool({
    required this.aiService,
    required this.inventory,
    required this.config,
  });

  final AiService aiService;
  final ToolInventory inventory;
  final AgentConfig config;

  final _stateController = StreamController<AgentRunState>.broadcast();
  final _resultController = StreamController<ScanResult>.broadcast();

  Stream<AgentRunState> get stateStream => _stateController.stream;
  Stream<ScanResult> get resultStream => _resultController.stream;

  AgentRunState _state = const AgentRunState(runId: '', lanes: [], log: []);
  AgentRunState get state => _state;

  final List<StreamSubscription<AgentEvent>> _subs = [];

  Future<void> run(ScanTarget target) async {
    final runId = DateTime.now().microsecondsSinceEpoch.toString();
    final workDir = _resolveWorkDir(target);
    final auditSink = _openAuditLog(runId);
    void audit(String line) {
      final stamped = '${DateTime.now().toIso8601String()} $line';
      auditSink?.writeln(stamped);
      _emit(runId: runId, log: _state.log.toList()..add(stamped));
    }

    final provider = aiService.activeProvider;
    if (provider == null || !provider.isConfigured) {
      _emit(
        runId: runId,
        log: _state.log.toList()
          ..add(
            'No AI provider configured — set one up in AI Providers first.',
          ),
        running: false,
      );
      await _close(auditSink);
      return;
    }

    final tasks = _tasksFor(target, runId).take(config.maxAgents).toList();
    final lanes = {
      for (final t in tasks) t.id: AgentLaneState(id: t.id, focus: t.focus),
    };
    final sessions = <String, AgentSession>{};
    final laneStart = <String, DateTime>{};
    _emit(runId: runId, lanes: lanes.values.toList(), running: true);
    audit(
      'START agent run $runId with ${tasks.length} agents on '
      'target kind ${target.kind.name}',
    );

    await Future.wait(
      tasks.map((task) async {
        final dispatcher = AgentToolDispatcher(
          inventory: inventory,
          target: target,
          workDir: workDir,
          audit: audit,
        );
        final session = AgentSession(
          provider: provider,
          task: task,
          inventory: inventory,
          dispatcher: dispatcher,
          maxTurns: config.maxTurns,
        );
        sessions[task.id] = session;
        laneStart[task.id] = DateTime.now();

        final laneFin = Completer<void>();
        var lane = lanes[task.id]!;

        void update(AgentLaneState next) {
          lane = next;
          lanes[task.id] = next;
          _emit(runId: runId, lanes: lanes.values.toList(), running: true);
        }

        final sub = session.run().listen(
          (ev) {
            switch (ev) {
              case AgentStarted():
              case AgentThinking():
                break;
              case AgentToolCall():
                audit('AGENT ${task.id} TOOL ${ev.tool} ${ev.args.join(' ')}');
                update(
                  AgentLaneState(
                    id: task.id,
                    focus: task.focus,
                    status: AgentLaneStatus.runningTool,
                    currentTool: ev.tool,
                    turns: lane.turns + 1,
                    findings: lane.findings,
                  ),
                );
              case AgentToolResult():
                update(
                  AgentLaneState(
                    id: task.id,
                    focus: task.focus,
                    status: AgentLaneStatus.planning,
                    currentTool: null,
                    turns: lane.turns,
                    findings: lane.findings,
                  ),
                );
              case AgentFinding():
                update(
                  AgentLaneState(
                    id: task.id,
                    focus: task.focus,
                    status: lane.status,
                    currentTool: lane.currentTool,
                    turns: lane.turns,
                    findings: lane.findings + 1,
                  ),
                );
              case AgentFinished():
                audit('AGENT ${task.id} FINISHED: ${ev.summary}');
                update(
                  AgentLaneState(
                    id: task.id,
                    focus: task.focus,
                    status: AgentLaneStatus.done,
                    turns: lane.turns,
                    findings: session.reportedFindings.length,
                    summary: ev.summary,
                  ),
                );
                laneFin.complete();
              case AgentFailed():
                audit('AGENT ${task.id} FAILED: ${ev.error}');
                update(
                  AgentLaneState(
                    id: task.id,
                    focus: task.focus,
                    status: AgentLaneStatus.failed,
                    turns: lane.turns,
                    findings: session.reportedFindings.length,
                    error: ev.error,
                  ),
                );
                laneFin.complete();
            }
          },
          onError: (Object e) {
            audit('AGENT ${task.id} ERROR: $e');
            update(
              AgentLaneState(
                id: task.id,
                focus: task.focus,
                status: AgentLaneStatus.failed,
                findings: session.reportedFindings.length,
                error: '$e',
              ),
            );
            if (!laneFin.isCompleted) laneFin.complete();
          },
          onDone: () {
            if (!laneFin.isCompleted) laneFin.complete();
          },
        );
        _subs.add(sub);
        await laneFin.future;
      }),
    );

    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();

    final result = _buildResult(
      target,
      runId,
      tasks,
      lanes,
      sessions,
      laneStart,
      audit,
    );
    audit('END agent run $runId: ${result.counts.total} findings');
    await _close(auditSink);

    _emit(runId: runId, lanes: _state.lanes, running: false);
    if (!_resultController.isClosed) _resultController.add(result);
  }

  ScanResult _buildResult(
    ScanTarget target,
    String runId,
    List<AgentTask> tasks,
    Map<String, AgentLaneState> lanes,
    Map<String, AgentSession> sessions,
    Map<String, DateTime> laneStart,
    void Function(String) audit,
  ) {
    final findings = <Vulnerability>[];
    final outcomes = <ScannerOutcome>[];
    final finished = DateTime.now();

    for (final task in tasks) {
      final lane =
          lanes[task.id] ?? AgentLaneState(id: task.id, focus: task.focus);
      final sessionFindings =
          sessions[task.id]?.reportedFindings ?? const <Vulnerability>[];
      findings.addAll(sessionFindings);
      outcomes.add(
        ScannerOutcome(
          scannerName: 'agent.${task.category}',
          status: switch (lane.status) {
            AgentLaneStatus.done => ScannerStatus.success,
            AgentLaneStatus.failed => ScannerStatus.failed,
            _ => ScannerStatus.skipped,
          },
          duration: finished.difference(laneStart[task.id] ?? finished),
          findingsCount: sessionFindings.length,
          errorMessage: lane.error,
        ),
      );
    }

    return ScanResult(
      runId: 'agent-$runId',
      target: target,
      startedAt: laneStart.values.isEmpty
          ? finished
          : laneStart.values.reduce((a, b) => a.isBefore(b) ? a : b),
      finishedAt: finished,
      outcomes: outcomes,
      findings: findings,
      counts: _countSeverities(findings),
    );
  }

  /// Cancels all running agent sessions. In-flight subprocesses get killed
  /// when their streams cancel.
  void stop() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
    _emit(runId: _state.runId, lanes: _state.lanes, running: false);
  }

  void dispose() {
    stop();
    _stateController.close();
    _resultController.close();
  }

  // ── Internals ──

  List<AgentTask> _tasksFor(ScanTarget target, String runId) {
    final targetDesc = switch (target) {
      SourceDirTarget t => 'Flutter/source project at ${t.absolutePath}',
      GitUrlTarget t => 'git repository ${t.url}',
      ApkFileTarget t => 'APK file ${t.absolutePath}',
      LiveDeviceTarget t =>
        'live Android device ${t.adbSerial}, package ${t.packageName}',
      FileTarget t => 'single file ${t.absolutePath}',
    };

    final tasks = <AgentTask>[];
    for (final category in config.enabledCategories) {
      if (!_categoryApplies(category, target)) continue;
      final brief = switch (category) {
        'sast' =>
          'Static code analysis of $targetDesc. Find code-level '
              'vulnerabilities: injection, insecure crypto, hardcoded '
              'secrets, weak validation. Use read_file/list_dir plus '
              'available SAST tools.',
        'sca' =>
          'Dependency / supply-chain analysis of $targetDesc. Find '
              'vulnerable or outdated dependencies, license issues.',
        'host' =>
          'Host / project configuration audit of $targetDesc. Find '
              'misconfigurations, debug flags, insecure build settings, '
              'exposed tokens in config files.',
        'network' =>
          'Network / dynamic security checks for $targetDesc. Inspect '
              'declared network config, cleartext traffic, weak TLS '
              'settings. If the target is a live device, use adb.',
        _ => 'Security analysis of $targetDesc.',
      };
      tasks.add(
        AgentTask(
          id: 'agent-$runId-$category',
          focus: category.toUpperCase(),
          brief: brief,
          category: category,
        ),
      );
    }
    return tasks;
  }

  bool _categoryApplies(String category, ScanTarget target) =>
      switch (category) {
        'network' => target is LiveDeviceTarget || target is SourceDirTarget,
        'sca' => target is SourceDirTarget || target is GitUrlTarget,
        _ => true,
      };

  String _resolveWorkDir(ScanTarget target) => switch (target) {
    SourceDirTarget t => t.absolutePath,
    ApkFileTarget t => p.dirname(t.absolutePath),
    FileTarget t => p.dirname(t.absolutePath),
    _ => '.',
  };

  IOSink? _openAuditLog(String runId) {
    try {
      final dir = Directory(
        p.join(AppPaths.instance.appData.path, 'agent_runs'),
      );
      dir.createSync(recursive: true);
      return File(p.join(dir.path, '$runId.log')).openWrite();
    } catch (_) {
      return null;
    }
  }

  Future<void> _close(IOSink? sink) async {
    try {
      await sink?.flush();
      await sink?.close();
    } catch (_) {
      // Best-effort.
    }
  }

  SeverityCounts _countSeverities(List<Vulnerability> findings) {
    var c = 0, h = 0, m = 0, l = 0, i = 0;
    for (final f in findings) {
      switch (f.severity) {
        case Severity.critical:
          c++;
        case Severity.high:
          h++;
        case Severity.medium:
          m++;
        case Severity.low:
          l++;
        case Severity.info:
          i++;
      }
    }
    return SeverityCounts(critical: c, high: h, medium: m, low: l, info: i);
  }

  void _emit({
    required String runId,
    List<AgentLaneState>? lanes,
    List<String>? log,
    bool? running,
  }) {
    _state = AgentRunState(
      runId: runId,
      lanes: lanes ?? _state.lanes,
      log: log ?? _state.log,
      running: running ?? _state.running,
    );
    if (!_stateController.isClosed) _stateController.add(_state);
  }
}
