import 'package:flutter/material.dart';

import '../../../../domain/models/finding_tag.dart';
import '../../../../domain/models/vulnerability.dart';
import 'severity_chip.dart';
import 'tag_pill.dart';

class FindingTile extends StatelessWidget {
  const FindingTile({
    super.key,
    required this.finding,
    required this.selected,
    required this.onTap,
  });
  final Vulnerability finding;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer.withValues(alpha: 0.4) : null,
          border: Border(
            bottom: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
            left: BorderSide(
              color: selected ? scheme.primary : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SeverityChip(severity: finding.severity),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    finding.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TagPill(tag: FindingTag.fromVulnerability(finding), compact: true),
                      _meta(context, finding.ruleId, Icons.tag),
                      if (finding.affectedPackage != null)
                        _meta(
                          context,
                          '${finding.affectedPackage}@${finding.affectedVersion ?? "?"}',
                          Icons.inventory_2_outlined,
                        ),
                      if (finding.location != null)
                        _meta(
                          context,
                          '${finding.location!.filePath}:${finding.location!.startLine ?? "?"}',
                          Icons.code,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _meta(BuildContext context, String text, IconData icon) {
    final c = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: c),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: c)),
        ),
      ],
    );
  }
}
