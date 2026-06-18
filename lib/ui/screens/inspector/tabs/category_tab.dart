import 'package:flutter/material.dart';

import '../../../../domain/models/finding_tag.dart';
import '../../../../domain/models/scan_result.dart';
import '../../../../domain/models/severity.dart';
import '../../../../domain/models/vulnerability.dart';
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
      return const Center(child: Text('No scan results yet. Run a scan first.'));
    }
    final groups = <FindingTag, List<Vulnerability>>{};
    for (final f in result.findings) {
      groups.putIfAbsent(FindingTag.fromVulnerability(f), () => []).add(f);
    }
    final entries = groups.entries.toList()
      ..sort((a, b) {
        final maxSevA = a.value.fold<double>(0, (m, v) => v.severity.score > m ? v.severity.score : m);
        final maxSevB = b.value.fold<double>(0, (m, v) => v.severity.score > m ? v.severity.score : m);
        if (maxSevA != maxSevB) return maxSevB.compareTo(maxSevA);
        return b.value.length.compareTo(a.value.length);
      });

    if (entries.isEmpty) {
      return const Center(child: Text('No findings — clean scan.'));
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
    final cs = Theme.of(context).colorScheme;
    final sevCounts = _bySeverity(findings);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: tag.color.withValues(alpha: 0.3)),
      ),
      child: ExpansionTile(
        initiallyExpanded: findings.length <= 20,
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: tag.color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(tag.icon, color: tag.color),
        ),
        title: Text(tag.label,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Row(
          children: [
            Text('${findings.length} findings',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
            const SizedBox(width: 8),
            for (final s in [Severity.critical, Severity.high, Severity.medium, Severity.low, Severity.info])
              if ((sevCounts[s] ?? 0) > 0) ...[
                SeverityChip(severity: s, count: sevCounts[s]),
                const SizedBox(width: 4),
              ],
          ],
        ),
        children: [
          for (final f in (findings..sort((a, b) => b.severity.score.compareTo(a.severity.score))))
            ListTile(
              dense: true,
              leading: SeverityChip(severity: f.severity),
              title: Text(f.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${f.ruleId} · ${f.location?.filePath ?? f.scannerName}'
                '${f.location?.startLine != null ? ":${f.location!.startLine}" : ""}',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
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
