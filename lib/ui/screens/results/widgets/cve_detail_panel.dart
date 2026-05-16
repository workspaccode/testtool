import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../domain/models/vulnerability.dart';
import 'severity_chip.dart';

class CveDetailPanel extends StatelessWidget {
  const CveDetailPanel({super.key, required this.finding});
  final Vulnerability finding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SeverityChip(severity: finding.severity),
                const SizedBox(width: 8),
                if (finding.cvssScore != null)
                  Text(
                    'CVSS ${finding.cvssScore!.toStringAsFixed(1)}',
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                  ),
                const Spacer(),
                Text(
                  finding.ruleId,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontFamily: 'monospace',
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SelectableText(
              finding.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            if (finding.affectedPackage != null) _packageBox(context),
            const SizedBox(height: 16),
            _section(context, 'Description', finding.description),
            if (finding.remediation != null) ...[
              const SizedBox(height: 16),
              _section(context, 'Remediation', finding.remediation!),
            ],
            if (finding.references.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('References', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              ...finding.references.map(_refLink),
            ],
          ],
        ),
      ),
    );
  }

  Widget _packageBox(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Package',
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11)),
                SelectableText(
                  '${finding.affectedPackage} @ ${finding.affectedVersion ?? "?"}',
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ],
            ),
          ),
          if (finding.fixedVersion != null) ...[
            const Icon(Icons.arrow_forward),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fixed in',
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11)),
                SelectableText(
                  finding.fixedVersion!,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: Colors.green.shade400,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        SelectableText(body),
      ],
    );
  }

  Widget _refLink(String url) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: InkWell(
        onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        child: Row(
          children: [
            const Icon(Icons.open_in_new, size: 14),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                url,
                style: const TextStyle(
                  decoration: TextDecoration.underline,
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
