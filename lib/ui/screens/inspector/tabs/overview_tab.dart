import 'package:flutter/material.dart';

import '../../../../domain/models/finding_tag.dart';
import '../../../../domain/models/scan_result.dart';
import '../../../../domain/models/scan_target.dart';
import '../../../../domain/models/severity.dart';
import '../../../../domain/models/vulnerability.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/stat_card.dart';

class OverviewTab extends StatefulWidget {
  const OverviewTab({super.key, this.result});
  final ScanResult? result;

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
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

    final duration = result.finishedAt.difference(result.startedAt);

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(AppTokens.space6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(context, 'Scan Summary'),
            const SizedBox(height: AppTokens.space3),
            Wrap(
              spacing: AppTokens.space3,
              runSpacing: AppTokens.space3,
              children: [
                StatCard(
                  label: 'Total Findings',
                  value: result.counts.total.toString(),
                  icon: Icons.bug_report_outlined,
                  color: AppColors.accent(context),
                ),
                StatCard(
                  label: 'Critical',
                  value: result.counts.critical.toString(),
                  icon: Icons.error_outline,
                  color: AppColors.severity(context, Severity.critical),
                ),
                StatCard(
                  label: 'High',
                  value: result.counts.high.toString(),
                  icon: Icons.warning_amber_outlined,
                  color: AppColors.severity(context, Severity.high),
                ),
                StatCard(
                  label: 'Medium',
                  value: result.counts.medium.toString(),
                  icon: Icons.info_outline,
                  color: AppColors.severity(context, Severity.medium),
                ),
                StatCard(
                  label: 'Low',
                  value: result.counts.low.toString(),
                  icon: Icons.info_outlined,
                  color: AppColors.severity(context, Severity.low),
                ),
                StatCard(
                  label: 'Scan Time',
                  value: _formatDuration(duration),
                  icon: Icons.timer_outlined,
                  color: AppColors.textSecondary(context),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space6),
            _sectionTitle(context, 'Target'),
            const SizedBox(height: AppTokens.space2),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppTokens.space4),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: AppColors.hairline(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _targetLabel(result.target),
                    style: SecureappsTypography.headingSm(
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space1),
                  SelectableText(
                    _targetDetail(result.target),
                    style: SecureappsTypography.codeSm(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space6),
            _sectionTitle(context, 'Scanner Outcomes'),
            const SizedBox(height: AppTokens.space2),
            ...result.outcomes.map((o) => _scannerOutcomeCard(context, o)),
            const SizedBox(height: AppTokens.space6),
            _sectionTitle(context, 'Findings by Category'),
            const SizedBox(height: AppTokens.space2),
            _categoryBar(context, result.findings),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: SecureappsTypography.headingSm(
        color: AppColors.textPrimary(context),
      ),
    );
  }

  Widget _scannerOutcomeCard(BuildContext context, ScannerOutcome o) {
    final severity = switch (o.status) {
      ScannerStatus.success => Severity.low,
      ScannerStatus.partial => Severity.medium,
      ScannerStatus.failed => Severity.critical,
      ScannerStatus.skipped => Severity.info,
    };
    final statusColor = AppColors.severity(context, severity);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space2),
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space3),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Row(
          children: [
            Icon(Icons.circle, size: 8, color: statusColor),
            const SizedBox(width: AppTokens.space2),
            Expanded(
              child: Text(
                o.scannerName,
                style: SecureappsTypography.codeSm(
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
            Text(
              '${o.findingsCount} findings',
              style: SecureappsTypography.bodySm(
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(width: AppTokens.space4),
            Text(
              _formatDuration(o.duration),
              style: SecureappsTypography.codeSm(
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(width: AppTokens.space2),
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
                o.status.name.toUpperCase(),
                style: SecureappsTypography.labelSm(color: statusColor),
              ),
            ),
            if (o.errorMessage != null) ...[
              const SizedBox(width: AppTokens.space2),
              Expanded(
                child: Text(
                  o.errorMessage!,
                  style: SecureappsTypography.bodySm(
                    color: AppColors.severity(context, Severity.critical),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _categoryBar(BuildContext context, List<Vulnerability> findings) {
    final categories = <String, int>{};
    for (final f in findings) {
      categories[f.category.name] = (categories[f.category.name] ?? 0) + 1;
    }
    final total = findings.isEmpty ? 1 : findings.length;
    final categoryColors = {
      'sca': AppColors.tag(context, FindingTag.dependency),
      'sast': AppColors.tag(context, FindingTag.security),
      'mast': AppColors.tag(context, FindingTag.android),
      'uiux': AppColors.tag(context, FindingTag.uiux),
      'runtime': AppColors.tag(context, FindingTag.host),
    };

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          child: SizedBox(
            height: 24,
            child: Row(
              children: categories.entries.map((e) {
                final width = (e.value / total) * 400;
                final color =
                    categoryColors[e.key] ?? AppColors.textSecondary(context);
                return Container(
                  width: width.clamp(4.0, 400.0),
                  color: color.withValues(alpha: 0.7),
                  child: Center(
                    child: Text(
                      e.value > 0 ? '${e.key.toUpperCase()} ${e.value}' : '',
                      style: SecureappsTypography.labelSm(
                        color: AppColors.onAccent(context),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space2),
        Wrap(
          spacing: AppTokens.space4,
          children: categories.entries.map((e) {
            final color =
                categoryColors[e.key] ?? AppColors.textSecondary(context);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(AppTokens.radiusXs),
                  ),
                ),
                const SizedBox(width: AppTokens.space1),
                Text(
                  '${e.key.toUpperCase()}: ${e.value}',
                  style: SecureappsTypography.bodySm(
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    if (d.inSeconds < 60) return '${d.inSeconds}s';
    return '${d.inMinutes}m ${d.inSeconds % 60}s';
  }

  String _targetLabel(ScanTarget t) => switch (t) {
    SourceDirTarget _ => 'Flutter Project',
    GitUrlTarget _ => 'Git Repository',
    ApkFileTarget _ => 'APK / AAB / IPA',
    LiveDeviceTarget _ => 'Live Device',
    FileTarget _ => 'Single File',
  };

  String _targetDetail(ScanTarget t) => switch (t) {
    SourceDirTarget t => t.absolutePath,
    GitUrlTarget t => t.url.toString(),
    ApkFileTarget t => t.absolutePath,
    LiveDeviceTarget t => '${t.packageName} (${t.adbSerial})',
    FileTarget t => t.absolutePath,
  };
}
