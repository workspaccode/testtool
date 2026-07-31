import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/scan_target.dart';
import '../../../state/ai_providers.dart';
import '../../../state/scan_providers.dart';
import 'ai_chat/chat_settings_drawer.dart';
import 'ai_chat/message_bubble.dart';

class AiChatTab extends ConsumerStatefulWidget {
  const AiChatTab({super.key});

  @override
  ConsumerState<AiChatTab> createState() => _AiChatTabState();
}

class _AiChatTabState extends ConsumerState<AiChatTab> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  StreamSubscription<String>? _streamSub;
  bool _isLoading = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _streamSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(activeAiProviderConfigProvider);
    final service = ref.read(aiServiceProvider);
    final history = ref.watch(aiChatHistoryProvider(service.activeSessionId));
    final errorCtx = ref.watch(errorContextProvider);
    final projectCtx = ref.watch(projectContextProvider);

    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(config?.type.displayName ?? 'No provider'),
        actions: [
          if (errorCtx != null)
            IconButton(
              icon: const Icon(Icons.bug_report_outlined),
              tooltip: 'Error context loaded',
              onPressed: () {},
            ),
          if (projectCtx != null)
            IconButton(
              icon: const Icon(Icons.folder_outlined),
              tooltip: 'Project context loaded',
              onPressed: () {},
            ),
          Builder(builder: (ctx) => IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Scaffold.of(ctx).openEndDrawer(),
          )),
        ],
      ),
      endDrawer: const AiSettingsDrawer(),
      body: Column(
        children: [
          // ── Project/Error context bar ──
          if (projectCtx != null || errorCtx != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: cs.tertiaryContainer.withValues(alpha: 0.3),
              child: Row(
                children: [
                  if (projectCtx != null) ...[
                    Icon(Icons.folder, size: 14, color: cs.tertiary),
                    const SizedBox(width: 4),
                    Text('Project loaded', style: TextStyle(fontSize: 11, color: cs.tertiary)),
                  ],
                  if (projectCtx != null && errorCtx != null)
                    const SizedBox(width: 12),
                  if (errorCtx != null) ...[
                    Icon(Icons.bug_report, size: 14, color: cs.error),
                    const SizedBox(width: 4),
                    Text('Error loaded', style: TextStyle(fontSize: 11, color: cs.error)),
                  ],
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      ref.read(errorContextProvider.notifier).state = null;
                      ref.read(projectContextProvider.notifier).state = null;
                    },
                    child: const Text('Clear', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),

          // ── Messages ──
          Expanded(
            child: history.isEmpty
                ? _emptyState(cs)
                : Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(12),
                      itemCount: history.length,
                      itemBuilder: (_, i) => MessageBubble(message: history[i]),
                    ),
                  ),
          ),

          // ── Input area ──
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              border: Border(top: BorderSide(color: cs.outlineVariant)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      enabled: !_isLoading,
                      decoration: InputDecoration(
                        hintText: config == null
                            ? 'Configure AI provider in settings'
                            : 'Ask AI about scan results...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        filled: true,
                        fillColor: cs.surfaceContainerHighest,
                      ),
                      onSubmitted: (_isLoading || config == null)
                          ? null
                          : (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed:
                        (_isLoading || config == null) ? null : _send,
                    icon: _isLoading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: cs.primary),
                          )
                        : Icon(Icons.send_rounded, color: cs.primary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(ColorScheme cs) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome, size: 48, color: cs.outline),
          const SizedBox(height: 16),
          Text('AI Assistant', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Select a provider in settings to start chatting.\n'
            'Use error context to auto-fix issues.',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.outline),
          ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();

    final service = ref.read(aiServiceProvider);
    final errorCtx = ref.read(errorContextProvider);
    final projectCtx = ref.read(projectContextProvider);

    // Resolve project path if active target is sourceDir
    String? projectPath;
    final activeTarget = ref.read(activeTargetProvider);
    if (activeTarget is SourceDirTarget) {
      projectPath = activeTarget.absolutePath;
    }

    setState(() => _isLoading = true);

    // Auto-read local skills and instructions (.claude/skills, .claudecode, .opencode, .gemini_instructions)
    final localRules = await service.readLocalSkillsAndInstructions(projectPath);

    final system = StringBuffer('You are a Flutter/Dart security expert assistant.');
    if (localRules.isNotEmpty) {
      system.write('\n\nUse the following local project rules, skills, and coding instructions to guide your response:\n$localRules');
    }
    if (projectCtx != null) {
      system.write('\n\nCurrent project context:\n$projectCtx');
    }
    if (errorCtx != null) {
      system.write('\n\nCurrent error to fix:\n$errorCtx');
    }

    _streamSub = service.streamMessage(text, systemPrompt: system.toString())
        .listen(null, onDone: () {
      if (mounted) setState(() => _isLoading = false);
    });
    _streamSub!.onData((_) {
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
          setState(() {});
        });
      }
    });
  }
}
