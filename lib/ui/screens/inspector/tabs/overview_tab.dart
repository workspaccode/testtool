import 'package:flutter/material.dart';

import '../../../../domain/models/scan_result.dart';
import '../../../../domain/models/scan_target.dart';
import '../../../../domain/models/vulnerability.dart';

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
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_outlined, size: 64),
            SizedBox(height: 16),
            Text('No scan results yet. Run a scan first.'),
          ],
        ),
      );
    }

    final cs = Theme.of(context).colorScheme;
    final duration = result.finishedAt.difference(result.startedAt);

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(context, 'Scan Summary'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _statCard(context, 'Total Findings', result.counts.total.toString(), Icons.bug_report_outlined, cs.primary),
                _statCard(context, 'Critical', result.counts.critical.toString(), Icons.error_outline, const Color(0xFFB00020)),
                _statCard(context, 'High', result.counts.high.toString(), Icons.warning_amber_outlined, const Color(0xFFE65100)),
                _statCard(context, 'Medium', result.counts.medium.toString(), Icons.info_outline, const Color(0xFFF9A825)),
                _statCard(context, 'Low', result.counts.low.toString(), Icons.info_outlined, const Color(0xFF1976D2)),
                _statCard(context, 'Scan Time', _formatDuration(duration), Icons.timer_outlined, cs.secondary),
              ],
            ),
            const SizedBox(height: 24),
            _sectionTitle(context, 'Target'),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_targetLabel(result.target), style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(_targetDetail(result.target), style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _sectionTitle(context, 'Scanner Outcomes'),
            const SizedBox(height: 8),
            ...result.outcomes.map((o) => _scannerOutcomeCard(context, o)),
            const SizedBox(height: 24),
            _sectionTitle(context, 'Findings by Category'),
            const SizedBox(height: 8),
            _categoryBar(context, result.findings),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(title, style: Theme.of(context).textTheme.titleLarge);
  }

  Widget _statCard(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      width: 160,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(value, style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: color)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _scannerOutcomeCard(BuildContext context, ScannerOutcome o) {
    final cs = Theme.of(context).colorScheme;
    final statusColor = switch (o.status) {
      ScannerStatus.success => Colors.green,
      ScannerStatus.partial => Colors.orange,
      ScannerStatus.failed => Colors.red,
      ScannerStatus.skipped => Colors.grey,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(Icons.circle, size: 10, color: statusColor),
            const SizedBox(width: 8),
            Expanded(child: Text(o.scannerName)),
            Text('${o.findingsCount} findings'),
            const SizedBox(width: 16),
            Text(_formatDuration(o.duration)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(o.status.name, style: TextStyle(fontSize: 11, color: statusColor)),
            ),
            if (o.errorMessage != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(o.errorMessage!, style: TextStyle(color: cs.error, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _categoryBar(BuildContext context, List<Vulnerability> findings) {
    final cs = Theme.of(context).colorScheme;
    final categories = <String, int>{};
    for (final f in findings) {
      categories[f.category.name] = (categories[f.category.name] ?? 0) + 1;
    }
    final total = findings.isEmpty ? 1 : findings.length;
    final categoryColors = {
      'sca': Colors.blue,
      'sast': Colors.orange,
      'mast': Colors.purple,
      'uiux': Colors.teal,
      'runtime': Colors.red,
    };

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 24,
            child: Row(
              children: categories.entries.map((e) {
                final width = (e.value / total) * 400;
                return Container(
                  width: width.clamp(4.0, 400.0),
                  color: categoryColors[e.key]?.withValues(alpha: 0.7) ?? cs.primary,
                  child: Center(
                    child: Text(
                      e.value > 0 ? '${e.key.toUpperCase()} ${e.value}' : '',
                      style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          children: categories.entries.map((e) {
            final color = categoryColors[e.key] ?? cs.primary;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 4),
                Text('${e.key.toUpperCase()}: ${e.value}', style: Theme.of(context).textTheme.bodySmall),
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
      };

  String _targetDetail(ScanTarget t) => switch (t) {
        SourceDirTarget t => t.absolutePath,
        GitUrlTarget t => t.url.toString(),
        ApkFileTarget t => t.absolutePath,
        LiveDeviceTarget t => '${t.packageName} (${t.adbSerial})',
      };
}
