import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/severity.dart';
import '../../../../domain/models/vulnerability.dart';
import '../../../state/scan_providers.dart';

class DependencyGraphTab extends ConsumerWidget {
  const DependencyGraphTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(latestResultProvider);
    if (result == null) {
      return const Center(child: Text('No scan results yet.'));
    }

    final scaFindings = result.findings.where((f) => f.category == ScanCategory.sca).toList();
    final nonScaFindings = result.findings.where((f) => f.category != ScanCategory.sca).toList();

    final packages = <String, List<Vulnerability>>{};
    for (final f in scaFindings) {
      final pkg = f.affectedPackage ?? 'unknown';
      packages.putIfAbsent(pkg, () => []).add(f);
    }

    if (packages.isEmpty && nonScaFindings.isEmpty) {
      return const Center(child: Text('No dependency vulnerabilities found.'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (packages.isNotEmpty) ...[
            Text('Dependency Tree — ${packages.length} packages with issues',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...packages.entries.map((e) => _PackageNode(
                  packageName: e.key,
                  vulnerabilities: e.value,
                  version: e.value.first.affectedVersion,
                  fixedVersion: e.value.first.fixedVersion,
                )),
          ],
          if (nonScaFindings.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Non-SCA Findings — ${nonScaFindings.length} issues',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...nonScaFindings.map((f) => _NonScaFindingCard(finding: f)),
          ],
        ],
      ),
    );
  }
}

class _PackageNode extends StatefulWidget {
  const _PackageNode({
    required this.packageName,
    required this.vulnerabilities,
    this.version,
    this.fixedVersion,
  });
  final String packageName;
  final List<Vulnerability> vulnerabilities;
  final String? version;
  final String? fixedVersion;

  @override
  State<_PackageNode> createState() => _PackageNodeState();
}

class _PackageNodeState extends State<_PackageNode> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxSeverity = widget.vulnerabilities.map((v) => v.severity.score).reduce((a, b) => a > b ? a : b);
    final color = Severity.values.firstWhere((s) => s.score == maxSeverity, orElse: () => Severity.info).colorValue;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: Color(color), width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      _expanded ? Icons.expand_more : Icons.chevron_right,
                      size: 20,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.extension, size: 20, color: Color(color)),
                    const SizedBox(width: 8),
                    Text(widget.packageName, style: Theme.of(context).textTheme.titleSmall),
                    if (widget.version != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('v${widget.version}', style: const TextStyle(fontSize: 11)),
                      ),
                    ],
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Color(color).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${widget.vulnerabilities.length} CVE${widget.vulnerabilities.length > 1 ? "s" : ""}',
                        style: TextStyle(fontSize: 11, color: Color(color)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(36, 0, 12, 12),
                child: Column(
                  children: widget.vulnerabilities.map((v) => _CveRow(vulnerability: v)).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CveRow extends StatelessWidget {
  const _CveRow({required this.vulnerability});
  final Vulnerability vulnerability;

  @override
  Widget build(BuildContext context) {
    final sevColor = Color(vulnerability.severity.colorValue);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6, right: 8),
            decoration: BoxDecoration(color: sevColor, shape: BoxShape.circle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      vulnerability.cveId ?? vulnerability.ruleId,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: sevColor,
                        fontSize: 13,
                      ),
                    ),
                    if (vulnerability.cvssScore != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        'CVSS ${vulnerability.cvssScore!.toStringAsFixed(1)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
                Text(vulnerability.title, style: Theme.of(context).textTheme.bodySmall),
                if (vulnerability.fixedVersion != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Fix: upgrade to v${vulnerability.fixedVersion}',
                      style: TextStyle(fontSize: 11, color: Colors.green.shade700),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NonScaFindingCard extends StatelessWidget {
  const _NonScaFindingCard({required this.finding});
  final Vulnerability finding;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sevColor = Color(finding.severity.colorValue);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: sevColor, width: 3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: sevColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                finding.category.name.toUpperCase(),
                style: TextStyle(fontSize: 10, color: sevColor, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(finding.ruleId, style: TextStyle(fontWeight: FontWeight.bold, color: sevColor, fontSize: 13)),
                  Text(finding.title, style: Theme.of(context).textTheme.bodySmall),
                  if (finding.location != null)
                    Text(
                      '${finding.location!.filePath}${finding.location!.startLine != null ? ":${finding.location!.startLine}" : ""}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontFamily: 'monospace', fontSize: 11),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
