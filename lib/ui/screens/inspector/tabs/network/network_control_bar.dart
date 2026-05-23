import 'package:flutter/material.dart';

import '../../../../../services/proxy/proxy_service.dart';

class NetworkControlBar extends StatelessWidget {
  const NetworkControlBar({
    super.key,
    required this.isActive,
    required this.state,
    required this.onToggle,
    required this.onClear,
    required this.recordCount,
  });

  final bool isActive;
  final ProxyState state;
  final Future<void> Function(bool enable) onToggle;
  final VoidCallback onClear;
  final int recordCount;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final running = state == ProxyState.running;
    final loading = state == ProxyState.starting || state == ProxyState.stopping;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: cs.outlineVariant)),
      ),
      child: Row(
        children: [
          _StatusIndicator(cs: cs, running: running, loading: loading),
          const SizedBox(width: 12),
          Text('Proxy: ${running ? '127.0.0.1:8888' : 'Stopped'}',
              style: Theme.of(context).textTheme.bodyMedium),
          const Spacer(),
          Text('$recordCount requests',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: loading ? null : () => onClear(),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Clear'),
          ),
          const SizedBox(width: 4),
          FilledButton.tonalIcon(
            onPressed: loading ? null : () => onToggle(!running),
            icon: Icon(
              running ? Icons.stop : Icons.play_arrow,
              size: 18,
            ),
            label: Text(running ? 'Stop' : 'Capture'),
          ),
        ],
      ),
    );
  }
}

class _StatusIndicator extends StatelessWidget {
  const _StatusIndicator({required this.cs, required this.running, required this.loading});

  final ColorScheme cs;
  final bool running;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: loading
            ? Colors.orange
            : running
                ? Colors.green
                : cs.outline,
      ),
      child: loading
          ? Center(
              child: SizedBox(
                width: 6,
                height: 6,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: Colors.white,
                ),
              ),
            )
          : null,
    );
  }
}
