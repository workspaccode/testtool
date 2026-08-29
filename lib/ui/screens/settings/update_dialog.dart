import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../services/update_service.dart';
import '../../theme/app_tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/app_dialog.dart';

Future<void> showUpdateDialog(BuildContext context, UpdateCheckResult result) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _UpdateDialog(result: result),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.result});
  final UpdateCheckResult result;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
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
    final release = widget.result.release;

    return AppDialog(
      title: widget.result.hasUpdate
          ? 'Update available'
          : 'You are up to date',
      icon: widget.result.hasUpdate
          ? Icons.system_update_alt
          : Icons.check_circle_outline,
      width: 520,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        if (widget.result.hasUpdate && release != null) ...[
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse(release.htmlUrl),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('Release notes'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.download),
            label: const Text('Download'),
            onPressed: () {
              final url = release.downloadUrl ?? release.htmlUrl;
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            },
          ),
        ],
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 360),
        child: Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scrollController,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _versionPill(
                      context,
                      'Installed',
                      widget.result.currentVersion,
                    ),
                    const SizedBox(width: AppTokens.space2),
                    const Icon(Icons.arrow_forward, size: 18),
                    const SizedBox(width: AppTokens.space2),
                    _versionPill(
                      context,
                      'Latest',
                      widget.result.latestVersion,
                      highlight: widget.result.hasUpdate,
                    ),
                  ],
                ),
                if (release != null && widget.result.hasUpdate) ...[
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    release.name,
                    style: SecureappsTypography.headingSm(
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space1),
                  Text(
                    'Published ${release.publishedAt.toLocal().toIso8601String().substring(0, 10)}',
                    style: SecureappsTypography.bodySm(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  Divider(
                    height: AppTokens.space6,
                    color: AppColors.hairline(context),
                  ),
                  if (release.body.isNotEmpty)
                    SelectableText(
                      release.body,
                      style: SecureappsTypography.codeSm(
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _versionPill(
  BuildContext context,
  String label,
  String version, {
  bool highlight = false,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppTokens.space2 + 2,
      vertical: AppTokens.space1,
    ),
    decoration: BoxDecoration(
      color: highlight
          ? AppColors.accent(context).withValues(alpha: 0.15)
          : AppColors.surfaceAlt(context),
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      border: Border.all(
        color: highlight
            ? AppColors.accent(
                context,
              ).withValues(alpha: AppTokens.severityBorderAlpha)
            : AppColors.hairline(context),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: SecureappsTypography.labelSm(
            color: AppColors.textTertiary(context),
          ),
        ),
        Text(
          'v$version',
          style: SecureappsTypography.codeSm(
            color: highlight
                ? AppColors.accent(context)
                : AppColors.textPrimary(context),
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
