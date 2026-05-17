import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../services/update_service.dart';

Future<void> showUpdateDialog(BuildContext context, UpdateCheckResult result) {
  final release = result.release;
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(
        result.hasUpdate ? Icons.system_update_alt : Icons.check_circle_outline,
        color: result.hasUpdate ? Colors.green : Theme.of(ctx).colorScheme.primary,
        size: 48,
      ),
      title: Text(result.hasUpdate ? 'Update available' : 'You are up to date'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 360),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _versionPill(ctx, 'Installed', result.currentVersion),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, size: 18),
                  const SizedBox(width: 8),
                  _versionPill(ctx, 'Latest', result.latestVersion,
                      highlight: result.hasUpdate),
                ],
              ),
              if (release != null && result.hasUpdate) ...[
                const SizedBox(height: 16),
                Text(release.name,
                    style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Published ${release.publishedAt.toLocal().toIso8601String().substring(0, 10)}',
                  style: Theme.of(ctx).textTheme.bodySmall,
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
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
        if (result.hasUpdate && release != null) ...[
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
    ),
  );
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
