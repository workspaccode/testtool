import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../services/ai/ai_models.dart';
import '../../../../state/ai_providers.dart';
import '../../../../theme/app_tokens.dart';
import '../../../../theme/typography.dart';

class AiSettingsDrawer extends ConsumerStatefulWidget {
  const AiSettingsDrawer({super.key});

  @override
  ConsumerState<AiSettingsDrawer> createState() => _AiSettingsDrawerState();
}

class _AiSettingsDrawerState extends ConsumerState<AiSettingsDrawer> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final configs = ref.watch(aiProvidersConfigProvider);
    final active = ref.watch(activeAiProviderConfigProvider);

    return Drawer(
      backgroundColor: AppColors.window(context),
      child: SafeArea(
        child: Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.all(AppTokens.space4),
            children: [
              Text(
                'AI Providers',
                style: SecureappsTypography.headingSm(
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: AppTokens.space2),
              Text(
                'Select and configure your AI provider.',
                style: SecureappsTypography.bodySm(
                  color: AppColors.textSecondary(context),
                ),
              ),
              Divider(
                height: AppTokens.space6,
                color: AppColors.hairline(context),
              ),
              ...configs.map(
                (c) => _ProviderCard(
                  config: c,
                  isActive: c.type == active?.type,
                  onToggle: () =>
                      ref.read(aiProvidersConfigProvider.notifier).setActive(c),
                  onUpdate: (updated) => ref
                      .read(aiProvidersConfigProvider.notifier)
                      .update(updated),
                ),
              ),
              const SizedBox(height: AppTokens.space4),
              OutlinedButton.icon(
                onPressed: () {
                  ref.read(aiServiceProvider).clearHistory(null);
                },
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Clear chat history'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderCard extends StatefulWidget {
  const _ProviderCard({
    required this.config,
    required this.isActive,
    required this.onToggle,
    required this.onUpdate,
  });
  final AiProviderConfig config;
  final bool isActive;
  final VoidCallback onToggle;
  final void Function(AiProviderConfig) onUpdate;

  @override
  State<_ProviderCard> createState() => _ProviderCardState();
}

class _ProviderCardState extends State<_ProviderCard> {
  late TextEditingController _keyCtrl;
  late TextEditingController _urlCtrl;
  late TextEditingController _modelCtrl;

  @override
  void initState() {
    super.initState();
    _keyCtrl = TextEditingController(text: widget.config.apiKey);
    _urlCtrl = TextEditingController(text: widget.config.baseUrl ?? '');
    _modelCtrl = TextEditingController(
      text: widget.config.model ?? widget.config.type.defaultModels.first,
    );
  }

  @override
  void didUpdateWidget(_ProviderCard old) {
    super.didUpdateWidget(old);
    if (old.config.apiKey != widget.config.apiKey) {
      _keyCtrl.text = widget.config.apiKey;
    }
    if (old.config.baseUrl != widget.config.baseUrl) {
      _urlCtrl.text = widget.config.baseUrl ?? '';
    }
    if (old.config.model != widget.config.model) {
      _modelCtrl.text =
          widget.config.model ?? widget.config.type.defaultModels.first;
    }
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    _urlCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.config;
    final active = widget.isActive;

    return Container(
      margin: const EdgeInsets.only(bottom: AppTokens.space3),
      padding: const EdgeInsets.all(AppTokens.space3),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(
          color: active
              ? AppColors.accent(
                  context,
                ).withValues(alpha: AppTokens.severityBorderAlpha)
              : AppColors.hairline(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.type.displayName,
                  style: SecureappsTypography.labelMd(
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              Switch(value: active, onChanged: (_) => widget.onToggle()),
            ],
          ),
          const SizedBox(height: AppTokens.space2),
          TextField(
            controller: _keyCtrl,
            style: SecureappsTypography.codeSm(
              color: AppColors.textPrimary(context),
            ),
            decoration: InputDecoration(
              labelText: 'API Key',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
            ),
            obscureText: true,
            onChanged: (v) {
              widget.onUpdate(
                AiProviderConfig(
                  type: c.type,
                  apiKey: v,
                  model: c.model,
                  baseUrl: _urlCtrl.text.isEmpty ? null : _urlCtrl.text,
                  enabled: active,
                ),
              );
            },
          ),
          const SizedBox(height: AppTokens.space2),
          TextField(
            controller: _urlCtrl,
            style: SecureappsTypography.codeSm(
              color: AppColors.textPrimary(context),
            ),
            decoration: InputDecoration(
              labelText: 'Base URL (optional)',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
            ),
            onChanged: (v) {
              widget.onUpdate(
                AiProviderConfig(
                  type: c.type,
                  apiKey: _keyCtrl.text,
                  model: c.model,
                  baseUrl: v.isEmpty ? null : v,
                  enabled: active,
                ),
              );
            },
          ),
          if (c.type == AiProviderType.ollama) ...[
            const SizedBox(height: AppTokens.space2),
            Text(
              'Local: leave empty (127.0.0.1:11434). '
              'Ollama Cloud: set https://ollama.com/v1 + API key '
              'from ollama.com.',
              style: SecureappsTypography.bodySm(
                color: AppColors.textTertiary(context),
              ),
            ),
          ],
          const SizedBox(height: AppTokens.space2),
          if (c.type == AiProviderType.ollama)
            // Free text: local + cloud model catalogs both move fast.
            TextField(
              controller: _modelCtrl,
              style: SecureappsTypography.codeSm(
                color: AppColors.textPrimary(context),
              ),
              decoration: InputDecoration(
                labelText: 'Model (e.g. glm-5.2 or qwen3-coder:480b)',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              ),
              onChanged: (v) {
                widget.onUpdate(
                  AiProviderConfig(
                    type: c.type,
                    apiKey: _keyCtrl.text,
                    model: v.isEmpty ? null : v,
                    baseUrl: _urlCtrl.text.isEmpty ? null : _urlCtrl.text,
                    enabled: active,
                  ),
                );
              },
            )
          else
            DropdownButtonFormField<String>(
              initialValue: c.model ?? c.type.defaultModels.first,
              isDense: true,
              decoration: InputDecoration(
                labelText: 'Model',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              ),
              items: c.type.defaultModels
                  .map(
                    (m) => DropdownMenuItem(
                      value: m,
                      child: Text(
                        m,
                        style: SecureappsTypography.codeSm(
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  widget.onUpdate(
                    AiProviderConfig(
                      type: c.type,
                      apiKey: _keyCtrl.text,
                      model: v,
                      baseUrl: _urlCtrl.text.isEmpty ? null : _urlCtrl.text,
                      enabled: active,
                    ),
                  );
                }
              },
            ),
        ],
      ),
    );
  }
}
