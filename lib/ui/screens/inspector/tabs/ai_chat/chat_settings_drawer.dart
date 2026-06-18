import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../services/ai/ai_models.dart';
import '../../../../state/ai_providers.dart';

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
    final cs = Theme.of(context).colorScheme;

    return Drawer(
      child: SafeArea(
        child: Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            children: [
              Text('AI Providers',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Select and configure your AI provider.',
                  style: TextStyle(color: cs.outline, fontSize: 13)),
              const Divider(height: 24),
              ...configs.map((c) => _ProviderCard(
                    config: c,
                    isActive: c.type == active?.type,
                    onToggle: () => ref.read(aiProvidersConfigProvider.notifier).setActive(c),
                    onUpdate: (updated) =>
                        ref.read(aiProvidersConfigProvider.notifier).update(updated),
                  )),
              const SizedBox(height: 16),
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

  @override
  void initState() {
    super.initState();
    _keyCtrl = TextEditingController(text: widget.config.apiKey);
    _urlCtrl = TextEditingController(text: widget.config.baseUrl ?? '');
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
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = widget.config;
    final active = widget.isActive;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: active ? cs.primaryContainer.withValues(alpha: 0.3) : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(c.type.displayName,
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              Switch(
                value: active,
                onChanged: (_) => widget.onToggle(),
              ),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _keyCtrl,
              decoration: InputDecoration(
                labelText: 'API Key',
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              obscureText: true,
              onChanged: (v) {
                widget.onUpdate(AiProviderConfig(
                  type: c.type,
                  apiKey: v,
                  model: c.model,
                  baseUrl: _urlCtrl.text.isEmpty ? null : _urlCtrl.text,
                  enabled: active,
                ));
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _urlCtrl,
              decoration: InputDecoration(
                labelText: 'Base URL (optional)',
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              onChanged: (v) {
                widget.onUpdate(AiProviderConfig(
                  type: c.type,
                  apiKey: _keyCtrl.text,
                  model: c.model,
                  baseUrl: v.isEmpty ? null : v,
                  enabled: active,
                ));
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: c.model ?? c.type.defaultModels.first,
              isDense: true,
              decoration: InputDecoration(
                labelText: 'Model',
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              items: c.type.defaultModels
                  .map((m) =>
                      DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 13))))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  widget.onUpdate(AiProviderConfig(
                    type: c.type,
                    apiKey: _keyCtrl.text,
                    model: v,
                    baseUrl: _urlCtrl.text.isEmpty ? null : _urlCtrl.text,
                    enabled: active,
                  ));
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
