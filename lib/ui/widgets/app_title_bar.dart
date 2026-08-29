import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/app_tokens.dart';
import '../theme/typography.dart';
import 'window_controls.dart';

/// Shared app title bar: traffic lights + drag region + title + actions.
/// Every screen uses this so window controls and dragging work app-wide.
class AppTitleBar extends StatelessWidget {
  const AppTitleBar({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.breadcrumb = const [],
    this.actions = const [],
    this.showTitleLabel = true,
  });

  /// Main title (top-level name of the current screen).
  final String title;

  /// Optional widget before the title (e.g. a back button).
  final Widget? leading;

  /// Muted text after the title, e.g. a device or target name.
  final String? subtitle;

  /// Small chips shown after the title (counts, statuses).
  final List<Widget> breadcrumb;

  /// Trailing widgets (buttons, menus). Right-aligned.
  final List<Widget> actions;

  /// Whether to render the title text itself (hide when the screen body
  /// already announces itself, like the results detail pane).
  final bool showTitleLabel;

  @override
  Widget build(BuildContext context) {
    return DragToMoveArea(
      child: Container(
        height: AppTokens.titleBarHeight,
        decoration: BoxDecoration(
          color: AppColors.window(context),
          border: Border(
            bottom: BorderSide(color: AppColors.hairline(context)),
          ),
        ),
        child: Row(
          children: [
            const MacosWindowControls(),
            if (leading != null) ...[
              const SizedBox(width: AppTokens.space2),
              leading!,
            ],
            const SizedBox(width: AppTokens.space4),
            if (showTitleLabel)
              Text(
                title,
                style: SecureappsTypography.headingSm(
                  color: AppColors.textPrimary(context),
                ),
              ),
            if (subtitle != null) ...[
              const SizedBox(width: AppTokens.space2),
              Text(
                subtitle!,
                style: SecureappsTypography.bodySm(
                  color: AppColors.textSecondary(context),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
            ...breadcrumb,
            const Spacer(),
            ...actions,
            const SizedBox(width: AppTokens.space4),
          ],
        ),
      ),
    );
  }
}
