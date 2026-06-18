import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../services/update_service.dart';

Future<void> showUpdateDialog(BuildContext context, UpdateCheckResult result) {
  return showDialog(
    context: context,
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
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return AlertDialog(
      icon: Icon(
        widget.result.hasUpdate ? Icons.system_update_alt : Icons.check_circle_outline,
        color: widget.result.hasUpdate ? Colors.green : cs.primary,
        size: 48,
      ),
      title: Text(widget.result.hasUpdate ? 'Update available' : 'You are up to date'),
      content: ConstrainedBox(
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
                    _versionPill(context, 'Installed', widget.result.currentVersion),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward, size: 18),
                    const SizedBox(width: 8),
                    _versionPill(context, 'Latest', widget.result.latestVersion,
                        highlight: widget.result.hasUpdate),
                  ],
                ),
                if (release != null && widget.result.hasUpdate) ...[
                  const SizedBox(height: 16),
                  Text(release.name,
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Published ${release.publishedAt.toLocal().toIso8601String().substring(0, 10)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const Divider(height: 24),
                  if (release.body.isNotEmpty)
                    SelectableText(
                      release.body,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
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
    );
  }
}

Widget _versionPill(BuildContext ctx, String label, String version,
    {bool highlight = false}) {
  final cs = Theme.of(ctx).colorScheme;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: highlight ? cs.primaryContainer : cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: highlight ? cs.primary : cs.outlineVariant,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
        Text(
          'v$version',
          style: TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w600,
            color: highlight ? cs.primary : cs.onSurface,
          ),
        ),
      ],
    ),
  );
}
