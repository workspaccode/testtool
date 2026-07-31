import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(SecureappsTokens.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: cs.outline.withValues(alpha: 0.6)),
            const SizedBox(height: SecureappsTokens.space4),
            Text(
              title,
              style: SecureappsTypography.headingLg(color: cs.onSurface),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: SecureappsTokens.space2),
            Text(
              message,
              style: SecureappsTypography.bodyMd(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: SecureappsTokens.space4),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
