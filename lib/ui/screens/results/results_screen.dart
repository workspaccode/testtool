import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/scan_result.dart';
import '../../../domain/models/severity.dart';
import '../../../domain/models/vulnerability.dart';
import '../../../reporting/exporters/html_exporter.dart';
import '../../../reporting/exporters/json_exporter.dart';
import '../../../reporting/exporters/sarif_exporter.dart';
import '../../state/scan_providers.dart';
import 'widgets/cve_detail_panel.dart';
import 'widgets/finding_tile.dart';
import 'widgets/severity_chip.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key});

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  Vulnerability? _selected;
  Severity? _severityFilter;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(latestResultProvider);
    if (result == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/'),
          ),
          title: const Text('Results'),
        ),
        body: const Center(child: Text('No scan run yet. Drop a project on the home screen.')),
      );
    }

    var findings = result.findings;
    if (_severityFilter != null) {
      findings = findings.where((f) => f.severity == _severityFilter).toList();
    }
    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      findings = findings
          .where((f) =>
              f.title.toLowerCase().contains(q) ||
              f.ruleId.toLowerCase().contains(q) ||
              (f.affectedPackage?.toLowerCase().contains(q) ?? false))
          .toList();
    }
    findings.sort((a, b) => b.severity.score.compareTo(a.severity.score));

    final counts = result.counts;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        title: Text('Results · ${result.findings.length} findings'),
        actions: [
          IconButton(
            tooltip: 'Open Inspector',
            icon: const Icon(Icons.analytics_outlined),
            onPressed: () => context.push('/inspector'),
          ),
          PopupMenuButton<String>(
            tooltip: 'Export',
            icon: const Icon(Icons.download),
            onSelected: (format) => _export(context, result, format),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'json', child: Text('Export JSON')),
              PopupMenuItem(value: 'sarif', child: Text('Export SARIF (VS Code)')),
              PopupMenuItem(value: 'html', child: Text('Export HTML')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _summaryBar(counts),
          _filterBar(),
          const Divider(height: 1),
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: 460,
                  child: findings.isEmpty
                      ? const Center(child: Text('No findings match filters'))
                      : ListView.builder(
                          itemCount: findings.length,
                          itemBuilder: (_, i) {
                            final f = findings[i];
                            return FindingTile(
                              finding: f,
                              selected: _selected?.id == f.id,
                              onTap: () => setState(() => _selected = f),
                            );
                          },
                        ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _selected == null
                      ? const Center(child: Text('Select a finding'))
                      : CveDetailPanel(finding: _selected!),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryBar(SeverityCounts counts) {
    return Container(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          _severityButton(Severity.critical, counts.critical),
          _severityButton(Severity.high, counts.high),
          _severityButton(Severity.medium, counts.medium),
          _severityButton(Severity.low, counts.low),
          _severityButton(Severity.info, counts.info),
        ],
      ),
    );
  }

  Widget _severityButton(Severity sev, int count) {
    final active = _severityFilter == sev;
    return InkWell(
      onTap: () => setState(() => _severityFilter = active ? null : sev),
      borderRadius: BorderRadius.circular(999),
      child: AnimatedOpacity(
        opacity: count == 0 ? 0.4 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? Color(sev.colorValue) : Colors.transparent,
              width: 2,
            ),
          ),
          child: SeverityChip(severity: sev, count: count),
        ),
      ),
    );
  }

  Future<void> _export(BuildContext context, dynamic result, String format) async {
    final ext = format == 'sarif' ? 'sarif' : format;
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save $format report',
      fileName: 'vibeyard-report-${result.runId}.$ext',
      type: FileType.custom,
      allowedExtensions: [ext],
    );
    if (path == null) return;
    String content;
    switch (format) {
      case 'json':
        content = const JsonEncoder.withIndent('  ').convert(JsonExporter.export(result));
      case 'sarif':
        content = const JsonEncoder.withIndent('  ').convert(SarifExporter.export(result));
      case 'html':
        content = HtmlExporter.export(result);
      default:
        return;
    }
    await File(path).writeAsString(content);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved to $path')));
  }

  Widget _filterBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: TextField(
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Filter by title, rule, or package',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (v) => setState(() => _search = v),
      ),
    );
  }
}
