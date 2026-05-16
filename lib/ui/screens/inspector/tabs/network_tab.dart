import 'package:flutter/material.dart';

class NetworkTab extends StatelessWidget {
  const NetworkTab({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.network_check, size: 64, color: cs.outline),
          const SizedBox(height: 16),
          Text(
            'Network Inspector',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Capture and inspect HTTP/HTTPS traffic from the target app.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.symmetric(horizontal: 32),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _step(context, '1', 'Start mitmproxy sidecar'),
                const SizedBox(height: 8),
                _step(context, '2', 'Configure device/proxy settings'),
                const SizedBox(height: 8),
                _step(context, '3', 'Capture and analyze traffic'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: null,
            icon: const Icon(Icons.construction),
            label: const Text('Coming in a future release'),
          ),
        ],
      ),
    );
  }

  Widget _step(BuildContext context, String num, String label) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(num, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(width: 12),
        Text(label),
      ],
    );
  }
}
