import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../state/ai_providers.dart';

class ErrorContextPanel extends ConsumerWidget {
  const ErrorContextPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final errorCtx = ref.watch(errorContextProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.bug_report_outlined, size: 18, color: cs.error),
            const SizedBox(width: 8),
            Text('Error Context', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            if (errorCtx != null)
              TextButton.icon(
                onPressed: () => ref.read(errorContextProvider.notifier).state = null,
                icon: const Icon(Icons.clear, size: 16),
                label: const Text('Clear'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (errorCtx != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cs.errorContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              errorCtx,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontFamily: 'monospace', color: cs.onErrorContainer),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Paste error here...',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.all(8),
                ),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) {
                    ref.read(errorContextProvider.notifier).state = v.trim();
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: () {
                // Auto-capture: add a dialog to load from recent scan errors
                _showErrorHistoryDialog(context, ref);
              },
              icon: const Icon(Icons.history),
              tooltip: 'Recent errors',
            ),
          ],
        ),
      ],
    );
  }

  void _showErrorHistoryDialog(BuildContext context, WidgetRef ref) {
    final service = ref.read(aiServiceProvider);
    final last = service.lastError;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recent Errors'),
        content: SizedBox(
          width: double.maxFinite,
          child: last != null
              ? ListTile(
                  title: const Text('Last captured error'),
                  subtitle: Text(last, maxLines: 3, overflow: TextOverflow.ellipsis),
                  onTap: () {
                    ref.read(errorContextProvider.notifier).state = last;
                    Navigator.pop(ctx);
                  },
                )
              : const Text('No errors captured yet.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }
}
