import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/severity.dart';
import '../../../../domain/models/vulnerability.dart';
import '../../../state/scan_providers.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';

class DependencyGraphTab extends ConsumerStatefulWidget {
  const DependencyGraphTab({super.key});

  @override
  ConsumerState<DependencyGraphTab> createState() => _DependencyGraphTabState();
}

class _DependencyGraphTabState extends ConsumerState<DependencyGraphTab> {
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
    final result = ref.watch(latestResultProvider);
    if (result == null) {
      return Center(
        child: Text(
          'No scan results yet.',
          style: SecureappsTypography.bodyMd(
            color: AppColors.textSecondary(context),
          ),
        ),
      );
    }

    final scaFindings = result.findings
        .where((f) => f.category == ScanCategory.sca)
        .toList();
    final hostFindings = result.findings
        .where((f) => f.category == ScanCategory.host)
        .toList();

    final packages = <String, List<Vulnerability>>{};
    for (final f in scaFindings) {
      final pkg = f.affectedPackage ?? 'unknown';
      packages.putIfAbsent(pkg, () => []).add(f);
    }

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dependency Tree — ${packages.length} package${packages.length != 1 ? "s" : ""} with issues',
              style: SecureappsTypography.headingSm(
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space3),
            if (packages.isEmpty)
              _emptyState(
                context,
                Icons.check_circle_outline,
                'All dependencies up to date — no CVEs found',
              )
            else
              ...packages.entries.map(
                (e) => _PackageNode(
                  packageName: e.key,
                  vulnerabilities: e.value,
                  version: e.value.first.affectedVersion,
                  fixedVersion: e.value.first.fixedVersion,
                ),
              ),
            const SizedBox(height: AppTokens.space6),
            Text(
              'Host Machine Audit — ${hostFindings.length} issue${hostFindings.length != 1 ? "s" : ""}',
              style: SecureappsTypography.headingSm(
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space3),
            if (hostFindings.isEmpty)
              _emptyState(
                context,
                Icons.computer,
                'Host environment looks good',
              )
            else
              ...hostFindings.map((f) => _HostFindingCard(finding: f)),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, IconData icon, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: AppTokens.space4),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppColors.hairline(context)),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 28,
            color: AppColors.severity(context, Severity.low),
          ),
          const SizedBox(height: AppTokens.space2),
          Text(
            message,
            style: SecureappsTypography.bodyMd(
              color: AppColors.textSecondary(context),
            ),
          ),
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
    final maxSeverity = widget.vulnerabilities
        .map((v) => v.severity.score)
        .reduce((a, b) => a > b ? a : b);
    final severity = Severity.values.firstWhere(
      (s) => s.score == maxSeverity,
      orElse: () => Severity.info,
    );
    final color = AppColors.severity(context, severity);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space2),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border(
            left: BorderSide(color: color, width: 3),
            top: BorderSide(color: AppColors.hairline(context)),
            right: BorderSide(color: AppColors.hairline(context)),
            bottom: BorderSide(color: AppColors.hairline(context)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppTokens.radiusLg),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppTokens.space3),
                child: Row(
                  children: [
                    Icon(
                      _expanded ? Icons.expand_more : Icons.chevron_right,
                      size: 20,
                      color: AppColors.textSecondary(context),
                    ),
                    const SizedBox(width: AppTokens.space2),
                    Icon(Icons.extension, size: 20, color: color),
                    const SizedBox(width: AppTokens.space2),
                    Text(
                      widget.packageName,
                      style: SecureappsTypography.headingSm(
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    if (widget.version != null) ...[
                      const SizedBox(width: AppTokens.space2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt(context),
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusXs,
                          ),
                        ),
                        child: Text(
                          'v${widget.version}',
                          style: SecureappsTypography.codeSm(
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space2,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.severitySurface(context, severity),
                        borderRadius: BorderRadius.circular(AppTokens.radiusXs),
                        border: Border.all(
                          color: AppColors.severityBorder(context, severity),
                        ),
                      ),
                      child: Text(
                        '${widget.vulnerabilities.length} CVE${widget.vulnerabilities.length > 1 ? "s" : ""}',
                        style: SecureappsTypography.labelSm(color: color),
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
                  children: widget.vulnerabilities
                      .map((v) => _CveRow(vulnerability: v))
                      .toList(),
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
    final sevColor = AppColors.severity(context, vulnerability.severity);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.space1),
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
                      style: SecureappsTypography.codeSm(
                        color: sevColor,
                      ).copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (vulnerability.cvssScore != null) ...[
                      const SizedBox(width: AppTokens.space2),
                      Text(
                        'CVSS ${vulnerability.cvssScore!.toStringAsFixed(1)}',
                        style: SecureappsTypography.bodySm(
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  vulnerability.title,
                  style: SecureappsTypography.bodySm(
                    color: AppColors.textPrimary(context),
                  ),
                ),
                if (vulnerability.fixedVersion != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Fix: upgrade to v${vulnerability.fixedVersion}',
                      style: SecureappsTypography.bodySm(
                        color: AppColors.severity(context, Severity.low),
                      ),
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

class _HostFindingCard extends StatelessWidget {
  const _HostFindingCard({required this.finding});
  final Vulnerability finding;

  @override
  Widget build(BuildContext context) {
    final sevColor = AppColors.severity(context, finding.severity);
    final icon = _iconForRule(finding.ruleId);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space2),
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space3),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border(
            left: BorderSide(color: sevColor, width: 3),
            top: BorderSide(color: AppColors.hairline(context)),
            right: BorderSide(color: AppColors.hairline(context)),
            bottom: BorderSide(color: AppColors.hairline(context)),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: sevColor),
            const SizedBox(width: AppTokens.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.severitySurface(
                            context,
                            finding.severity,
                          ),
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusXs,
                          ),
                          border: Border.all(
                            color: AppColors.severityBorder(
                              context,
                              finding.severity,
                            ),
                          ),
                        ),
                        child: Text(
                          finding.ruleId,
                          style: SecureappsTypography.labelSm(color: sevColor),
                        ),
                      ),
                      const SizedBox(width: AppTokens.space2),
                      Text(
                        finding.severity.name.toUpperCase(),
                        style: SecureappsTypography.labelSm(color: sevColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space1),
                  Text(
                    finding.title,
                    style: SecureappsTypography.labelMd(
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space1),
                  Text(
                    finding.description,
                    style: SecureappsTypography.bodySm(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  if (finding.remediation != null) ...[
                    const SizedBox(height: AppTokens.space1),
                    Row(
                      children: [
                        Icon(
                          Icons.auto_fix_high,
                          size: 14,
                          color: AppColors.severity(context, Severity.low),
                        ),
                        const SizedBox(width: AppTokens.space1),
                        Expanded(
                          child: Text(
                            finding.remediation!,
                            style: SecureappsTypography.bodySm(
                              color: AppColors.severity(context, Severity.low),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconForRule(String ruleId) {
    if (ruleId.startsWith('HOST-FL-')) return Icons.flutter_dash;
    if (ruleId.startsWith('HOST-DART-')) return Icons.code;
    if (ruleId.startsWith('HOST-ADB-')) return Icons.phone_android;
    if (ruleId.startsWith('HOST-ENV-')) return Icons.key;
    if (ruleId.startsWith('HOST-GIT-')) return Icons.source;
    return Icons.computer;
  }
}
