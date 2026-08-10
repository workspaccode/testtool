import 'package:flutter/material.dart';

import '../theme/macos_tokens.dart';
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(MacosTokens.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: MacosText.tertiary(context)),
            const SizedBox(height: MacosTokens.space4),
            Text(
              title,
              style:
                  SecureappsTypography.headingLg(color: MacosText.primary(context)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: MacosTokens.space2),
            Text(
              message,
              style:
                  SecureappsTypography.bodyMd(color: MacosText.secondary(context)),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: MacosTokens.space4),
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