import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../theme/typography.dart';

/// Shared dialog shell: elevated surface, hairline border, popup shadow,
/// header + content + actions. Logic (contents, buttons) stays with callers.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.actions = const [],
    this.width = 480,
  });

  final String title;
  final Widget child;
  final IconData? icon;
  final List<Widget> actions;
  final double width;

  /// Pushes an [AppDialog] as a modal route.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required Widget child,
    IconData? icon,
    List<Widget> actions = const [],
    double width = 480,
    bool barrierDismissible = true,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (context) => AppDialog(
        title: title,
        icon: icon,
        actions: actions,
        width: width,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Container(
        width: width,
        constraints: const BoxConstraints(maxHeight: 640),
        decoration: BoxDecoration(
          color: AppColors.elevated(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
          border: Border.all(color: AppColors.hairlineStrong(context)),
          boxShadow: AppShadows.popup(context),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.space6,
                AppTokens.space4,
                AppTokens.space4,
                AppTokens.space2,
              ),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: AppColors.accent(context)),
                    const SizedBox(width: AppTokens.space2),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: SecureappsTypography.headingSm(
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      size: 18,
                      color: AppColors.textSecondary(context),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppColors.hairline(context)),
            Flexible(child: child),
            if (actions.isNotEmpty) ...[
              Divider(height: 1, color: AppColors.hairline(context)),
              Padding(
                padding: const EdgeInsets.all(AppTokens.space4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (final (i, action) in actions.indexed) ...[
                      if (i > 0) const SizedBox(width: AppTokens.space2),
                      action,
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
