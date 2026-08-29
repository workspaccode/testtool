import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/scan_target.dart';
import '../../../../domain/models/severity.dart';
import '../../../state/ai_providers.dart';
import '../../../state/scan_providers.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';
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

    return Scaffold(
      backgroundColor: AppColors.window(context),
      appBar: AppBar(
        backgroundColor: AppColors.window(context),
        surfaceTintColor: Colors.transparent,
        title: Text(
          config?.type.displayName ?? 'No provider',
          style: SecureappsTypography.labelMd(
            color: AppColors.textPrimary(context),
          ),
        ),
        actions: [
          if (errorCtx != null)
            IconButton(
              icon: Icon(
                Icons.bug_report_outlined,
                size: 18,
                color: AppColors.severity(context, Severity.critical),
              ),
              tooltip: 'Error context loaded',
              onPressed: () {},
            ),
          if (projectCtx != null)
            IconButton(
              icon: Icon(
                Icons.folder_outlined,
                size: 18,
                color: AppColors.textSecondary(context),
              ),
              tooltip: 'Project context loaded',
              onPressed: () {},
            ),
          Builder(
            builder: (ctx) => IconButton(
              icon: Icon(
                Icons.settings,
                size: 18,
                color: AppColors.textSecondary(context),
              ),
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
            ),
          ),
        ],
      ),
      endDrawer: const AiSettingsDrawer(),
      body: Column(
        children: [
          // ── Project/Error context bar ──
          if (projectCtx != null || errorCtx != null)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space3,
                vertical: AppTokens.space2,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                border: Border(
                  bottom: BorderSide(color: AppColors.hairline(context)),
                ),
              ),
              child: Row(
                children: [
                  if (projectCtx != null) ...[
                    Icon(
                      Icons.folder,
                      size: 14,
                      color: AppColors.accent(context),
                    ),
                    const SizedBox(width: AppTokens.space1),
                    Text(
                      'Project loaded',
                      style: SecureappsTypography.labelSm(
                        color: AppColors.accent(context),
                      ),
                    ),
                  ],
                  if (projectCtx != null && errorCtx != null)
                    const SizedBox(width: AppTokens.space3),
                  if (errorCtx != null) ...[
                    Icon(
                      Icons.bug_report,
                      size: 14,
                      color: AppColors.severity(context, Severity.critical),
                    ),
                    const SizedBox(width: AppTokens.space1),
                    Text(
                      'Error loaded',
                      style: SecureappsTypography.labelSm(
                        color: AppColors.severity(context, Severity.critical),
                      ),
                    ),
                  ],
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      ref.read(errorContextProvider.notifier).state = null;
                      ref.read(projectContextProvider.notifier).state = null;
                    },
                    child: Text(
                      'Clear',
                      style: SecureappsTypography.labelSm(
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // ── Messages ──
          Expanded(
            child: history.isEmpty
                ? _emptyState(context)
                : Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(AppTokens.space3),
                      itemCount: history.length,
                      itemBuilder: (_, i) => MessageBubble(message: history[i]),
                    ),
                  ),
          ),

          // ── Input area ──
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space3,
              AppTokens.space2,
              AppTokens.space3,
              AppTokens.space3,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              border: Border(
                top: BorderSide(color: AppColors.hairline(context)),
              ),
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
                      style: SecureappsTypography.bodyMd(
                        color: AppColors.textPrimary(context),
                      ),
                      decoration: InputDecoration(
                        hintText: config == null
                            ? 'Configure AI provider in settings'
                            : 'Ask AI about scan results...',
                        hintStyle: SecureappsTypography.bodyMd(
                          color: AppColors.textTertiary(context),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusLg,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space3,
                          vertical: 10,
                        ),
                        filled: true,
                        fillColor: AppColors.surfaceAlt(context),
                      ),
                      onSubmitted: (_isLoading || config == null)
                          ? null
                          : (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space2),
                  IconButton(
                    onPressed: (_isLoading || config == null) ? null : _send,
                    icon: _isLoading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.accent(context),
                            ),
                          )
                        : Icon(
                            Icons.send_rounded,
                            color: AppColors.accent(context),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt(context),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.auto_awesome,
              size: 24,
              color: AppColors.accent(context),
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          Text(
            'AI Assistant',
            style: SecureappsTypography.headingSm(
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: AppTokens.space2),
          Text(
            'Select a provider in settings to start chatting.\n'
            'Use error context to auto-fix issues.',
            textAlign: TextAlign.center,
            style: SecureappsTypography.bodyMd(
              color: AppColors.textSecondary(context),
            ),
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
    final localRules = await service.readLocalSkillsAndInstructions(
      projectPath,
    );

    final system = StringBuffer(
      'You are a Flutter/Dart security expert assistant.',
    );
    if (localRules.isNotEmpty) {
      system.write(
        '\n\nUse the following local project rules, skills, and coding instructions to guide your response:\n$localRules',
      );
    }
    if (projectCtx != null) {
      system.write('\n\nCurrent project context:\n$projectCtx');
    }
    if (errorCtx != null) {
      system.write('\n\nCurrent error to fix:\n$errorCtx');
    }

    _streamSub = service
        .streamMessage(text, systemPrompt: system.toString())
        .listen(
          null,
          onDone: () {
            if (mounted) setState(() => _isLoading = false);
          },
        );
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
