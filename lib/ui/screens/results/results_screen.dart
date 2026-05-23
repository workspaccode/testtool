import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/finding_tag.dart';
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
import 'widgets/tag_pill.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key});

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  Vulnerability? _selected;
  Severity? _severityFilter;
  FindingTag? _tagFilter;
  String _search = '';
  bool _groupByTag = false;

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

    final all = result.findings;
    var findings = all;
    if (_severityFilter != null) {
      findings = findings.where((f) => f.severity == _severityFilter).toList();
    }
    if (_tagFilter != null) {
      findings = findings.where((f) => FindingTag.fromVulnerability(f) == _tagFilter).toList();
    }
    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      findings = findings.where((f) =>
          f.title.toLowerCase().contains(q) ||
          f.ruleId.toLowerCase().contains(q) ||
          (f.affectedPackage?.toLowerCase().contains(q) ?? false) ||
          (f.location?.filePath.toLowerCase().contains(q) ?? false)).toList();
    }
    findings.sort((a, b) => b.severity.score.compareTo(a.severity.score));

    final counts = result.counts;
    final tagCounts = _countTags(all);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        title: Text('Results Â· ${result.findings.length} findings Â· ${tagCounts.length} categories'),
        actions: [
          IconButton(
            tooltip: _groupByTag ? 'Flat list' : 'Group by category',
            icon: Icon(_groupByTag ? Icons.view_list : Icons.category),
            onPressed: () => setState(() => _groupByTag = !_groupByTag),
          ),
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
          _tagFilterBar(tagCounts),
          _filterBar(),
          const Divider(height: 1),
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: 480,
                  child: findings.isEmpty
                      ? const Center(child: Text('No findings match filters'))
                      : _groupByTag
                          ? _GroupedList(
                              findings: findings,
                              selected: _selected,
                              onTap: (f) => setState(() => _selected = f),
                            )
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

  Map<FindingTag, int> _countTags(List<Vulnerability> findings) {
    final m = <FindingTag, int>{};
    for (final f in findings) {
      final t = FindingTag.fromVulnerability(f);
      m[t] = (m[t] ?? 0) + 1;
    }
    return m;
  }

  Widget _summaryBar(SeverityCounts counts) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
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

  Widget _tagFilterBar(Map<FindingTag, int> tagCounts) {
    if (tagCounts.isEmpty) return const SizedBox.shrink();
    final tags = tagCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final entry in tags) ...[
              InkWell(
                onTap: () => setState(() =>
                    _tagFilter = _tagFilter == entry.key ? null : entry.key),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _tagFilter == entry.key
                          ? entry.key.color
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: TagPill(tag: entry.key, count: entry.value),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _export(BuildContext context, dynamic result, String format) async {
    final ext = format == 'sarif' ? 'sarif' : format;
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save $format report',
      fileName: 'secureapps-report-${result.runId}.$ext',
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
          hintText: 'Filter by title, rule, package, or file path',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (v) => setState(() => _search = v),
      ),
    );
  }
}

class _GroupedList extends StatelessWidget {
  const _GroupedList({
    required this.findings,
    required this.selected,
    required this.onTap,
  });
  final List<Vulnerability> findings;
  final Vulnerability? selected;
  final ValueChanged<Vulnerability> onTap;

  @override
  Widget build(BuildContext context) {
    final groups = <FindingTag, List<Vulnerability>>{};
    for (final f in findings) {
      groups.putIfAbsent(FindingTag.fromVulnerability(f), () => []).add(f);
    }
    final entries = groups.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (_, i) {
        final entry = entries[i];
        return ExpansionTile(
          initiallyExpanded: i < 3,
          leading: Icon(entry.key.icon, color: entry.key.color),
          title: Text(entry.key.label,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${entry.value.length} findings'),
          childrenPadding: EdgeInsets.zero,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          children: entry.value
              .map((f) => FindingTile(
                    finding: f,
                    selected: selected?.id == f.id,
                    onTap: () => onTap(f),
                  ))
              .toList(),
        );
      },
    );
  }
}

