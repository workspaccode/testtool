import 'package:flutter/material.dart';

import '../../../../../services/proxy/proxy_service.dart';
import '../../../../theme/app_tokens.dart';
import '../../../../theme/typography.dart';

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
    final running = state == ProxyState.running;
    final loading =
        state == ProxyState.starting || state == ProxyState.stopping;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space4,
        vertical: AppTokens.space2,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        border: Border(bottom: BorderSide(color: AppColors.hairline(context))),
      ),
      child: Row(
        children: [
          _StatusIndicator(running: running, loading: loading),
          const SizedBox(width: AppTokens.space3),
          Text(
            'Proxy: ${running ? '127.0.0.1:8888' : 'Stopped'}',
            style: SecureappsTypography.codeSm(
              color: AppColors.textPrimary(context),
            ),
          ),
          const Spacer(),
          Text(
            '$recordCount requests',
            style: SecureappsTypography.bodySm(
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(width: AppTokens.space2),
          TextButton.icon(
            onPressed: loading ? null : () => onClear(),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Clear'),
          ),
          const SizedBox(width: AppTokens.space1),
          FilledButton.tonalIcon(
            onPressed: loading ? null : () => onToggle(!running),
            icon: Icon(running ? Icons.stop : Icons.play_arrow, size: 18),
            label: Text(running ? 'Stop' : 'Capture'),
          ),
        ],
      ),
    );
  }
}

class _StatusIndicator extends StatelessWidget {
  const _StatusIndicator({required this.running, required this.loading});
  final bool running;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final color = loading
        ? AppColors.textTertiary(context)
        : running
        ? AppColors.success(context)
        : AppColors.textTertiary(context);
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: loading
          ? Center(
              child: SizedBox(
                width: 6,
                height: 6,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: AppColors.window(context),
                ),
              ),
            )
          : null,
    );
  }
}
