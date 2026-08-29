import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../theme/typography.dart';

/// Standard empty state: icon in an inset circle, title, message, optional
/// action. Use instead of hand-rolled per-screen empty UI.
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
        padding: const EdgeInsets.all(AppTokens.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt(context),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hairline(context)),
              ),
              child: Icon(
                icon,
                size: 28,
                color: AppColors.textTertiary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space4),
            Text(
              title,
              style: SecureappsTypography.headingSm(
                color: AppColors.textPrimary(context),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppTokens.space2),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                message,
                style: SecureappsTypography.bodyMd(
                  color: AppColors.textSecondary(context),
                ),
                textAlign: TextAlign.center,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppTokens.space4),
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
