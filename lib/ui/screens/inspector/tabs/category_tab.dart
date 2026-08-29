import 'package:flutter/material.dart';

import '../../../../domain/models/finding_tag.dart';
import '../../../../domain/models/scan_result.dart';
import '../../../../domain/models/severity.dart';
import '../../../../domain/models/vulnerability.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';
import '../../../widgets/empty_state.dart';
import '../../results/widgets/severity_chip.dart';
import '../../results/widgets/tag_pill.dart';

class CategoryTab extends StatefulWidget {
  const CategoryTab({super.key, this.result});
  final ScanResult? result;

  @override
  State<CategoryTab> createState() => _CategoryTabState();
}

class _CategoryTabState extends State<CategoryTab> {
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
    final result = widget.result;
    if (result == null) {
      return const EmptyState(
        icon: Icons.search_off_outlined,
        title: 'No scan results yet',
        message:
            'Run a scan first — the inspector picks up the latest result automatically.',
      );
    }
    final groups = <FindingTag, List<Vulnerability>>{};
    for (final f in result.findings) {
      groups.putIfAbsent(FindingTag.fromVulnerability(f), () => []).add(f);
    }
    final entries = groups.entries.toList()
      ..sort((a, b) {
        final maxSevA = a.value.fold<double>(
          0,
          (m, v) => v.severity.score > m ? v.severity.score : m,
        );
        final maxSevB = b.value.fold<double>(
          0,
          (m, v) => v.severity.score > m ? v.severity.score : m,
        );
        if (maxSevA != maxSevB) return maxSevB.compareTo(maxSevA);
        return b.value.length.compareTo(a.value.length);
      });

    if (entries.isEmpty) {
      return const EmptyState(
        icon: Icons.verified_outlined,
        title: 'Clean scan',
        message: 'No findings in this result.',
      );
    }

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: entries
                .map((e) => TagPill(tag: e.key, count: e.value.length))
                .toList(),
          ),
          const SizedBox(height: 24),
          for (final e in entries) _CategoryCard(tag: e.key, findings: e.value),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.tag, required this.findings});
  final FindingTag tag;
  final List<Vulnerability> findings;

  @override
  Widget build(BuildContext context) {
    final sevCounts = _bySeverity(findings);
    return Card(
      margin: const EdgeInsets.only(bottom: AppTokens.space4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        side: BorderSide(color: AppColors.hairline(context)),
      ),
      child: ExpansionTile(
        initiallyExpanded: findings.length <= 20,
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.tag(context, tag).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: AppColors.tag(
                context,
                tag,
              ).withValues(alpha: AppTokens.severityBorderAlpha),
            ),
          ),
          child: Icon(tag.icon, color: AppColors.tag(context, tag)),
        ),
        title: Text(
          tag.label,
          style: SecureappsTypography.headingSm(
            color: AppColors.textPrimary(context),
          ),
        ),
        subtitle: Row(
          children: [
            Text(
              '${findings.length} findings',
              style: SecureappsTypography.bodySm(
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(width: AppTokens.space2),
            for (final s in [
              Severity.critical,
              Severity.high,
              Severity.medium,
              Severity.low,
              Severity.info,
            ])
              if ((sevCounts[s] ?? 0) > 0) ...[
                SeverityChip(severity: s, count: sevCounts[s]),
                const SizedBox(width: AppTokens.space1),
              ],
          ],
        ),
        children: [
          for (final f
              in (findings
                ..sort((a, b) => b.severity.score.compareTo(a.severity.score))))
            ListTile(
              dense: true,
              leading: SeverityChip(severity: f.severity),
              title: Text(
                f.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${f.ruleId} · ${f.location?.filePath ?? f.scannerName}'
                '${f.location?.startLine != null ? ":${f.location!.startLine}" : ""}',
                style: SecureappsTypography.codeSm(
                  color: AppColors.textSecondary(context),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Map<Severity, int> _bySeverity(List<Vulnerability> list) {
    final m = <Severity, int>{};
    for (final f in list) {
      m[f.severity] = (m[f.severity] ?? 0) + 1;
    }
    return m;
  }
}
