import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class EscapeIntent extends Intent {
  const EscapeIntent();
}

class SearchIntent extends Intent {
  const SearchIntent();
}

class GroupToggleIntent extends Intent {
  const GroupToggleIntent();
}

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

  late final ScrollController _scrollController;
  late final FocusNode _searchFocusNode;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _searchFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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

    final searchIntent = const SearchIntent();
    final escapeIntent = const EscapeIntent();
    final toggleGroupIntent = const GroupToggleIntent();

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.escape): escapeIntent,
        SingleActivator(LogicalKeyboardKey.keyF, control: !Platform.isMacOS, meta: Platform.isMacOS): searchIntent,
        SingleActivator(LogicalKeyboardKey.keyG, control: !Platform.isMacOS, meta: Platform.isMacOS): toggleGroupIntent,
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          EscapeIntent: CallbackAction<EscapeIntent>(
            onInvoke: (_) {
              if (_selected != null) {
                setState(() => _selected = null);
              } else {
                context.go('/');
              }
              return null;
            },
          ),
          SearchIntent: CallbackAction<SearchIntent>(
            onInvoke: (_) {
              _searchFocusNode.requestFocus();
              return null;
            },
          ),
          GroupToggleIntent: CallbackAction<GroupToggleIntent>(
            onInvoke: (_) {
              setState(() => _groupByTag = !_groupByTag);
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.go('/'),
              ),
              title: Text('Results · ${result.findings.length} findings · ${tagCounts.length} categories'),
              actions: [
                IconButton(
                  tooltip: _groupByTag ? 'Flat list (Ctrl+G)' : 'Group by category (Ctrl+G)',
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
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompact = constraints.maxWidth < 900.0;
                      final listWidth = constraints.maxWidth < 1200.0 ? 360.0 : 480.0;

                      if (isCompact) {
                        if (_selected != null) {
                          return Stack(
                            children: [
                              CveDetailPanel(finding: _selected!),
                              Positioned(
                                top: 12,
                                left: 12,
                                child: CircleAvatar(
                                  backgroundColor: scheme.surfaceContainerHighest,
                                  child: IconButton(
                                    icon: const Icon(Icons.arrow_back),
                                    onPressed: () => setState(() => _selected = null),
                                    tooltip: 'Back to findings list',
                                  ),
                                ),
                              ),
                            ],
                          );
                        }
                        return findings.isEmpty
                            ? const Center(child: Text('No findings match filters'))
                            : _groupByTag
                                ? _GroupedList(
                                    findings: findings,
                                    selected: _selected,
                                    onTap: (f) => setState(() => _selected = f),
                                  )
                                : Scrollbar(
                                    controller: _scrollController,
                                    thumbVisibility: true,
                                    child: ListView.builder(
                                      controller: _scrollController,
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
                                  );
                      }

                      // Split screen layout
                      return Row(
                        children: [
                          SizedBox(
                            width: listWidth,
                            child: findings.isEmpty
                                ? const Center(child: Text('No findings match filters'))
                                : _groupByTag
                                    ? _GroupedList(
                                        findings: findings,
                                        selected: _selected,
                                        onTap: (f) => setState(() => _selected = f),
                                      )
                                    : Scrollbar(
                                        controller: _scrollController,
                                        thumbVisibility: true,
                                        child: ListView.builder(
                                          controller: _scrollController,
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
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(
                            child: _selected == null
                                ? const Center(child: Text('Select a finding'))
                                : CveDetailPanel(finding: _selected!),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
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
        focusNode: _searchFocusNode,
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Filter by title, rule, package, or file path (Ctrl+F to focus)',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (v) => setState(() => _search = v),
      ),
    );
  }
}

class _GroupedList extends StatefulWidget {
  const _GroupedList({
    required this.findings,
    required this.selected,
    required this.onTap,
  });
  final List<Vulnerability> findings;
  final Vulnerability? selected;
  final ValueChanged<Vulnerability> onTap;

  @override
  State<_GroupedList> createState() => _GroupedListState();
}

class _GroupedListState extends State<_GroupedList> {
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
    final groups = <FindingTag, List<Vulnerability>>{};
    for (final f in widget.findings) {
      groups.putIfAbsent(FindingTag.fromVulnerability(f), () => []).add(f);
    }
    final entries = groups.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: ListView.builder(
        controller: _scrollController,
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
                      selected: widget.selected?.id == f.id,
                      onTap: () => widget.onTap(f),
                    ))
                .toList(),
          );
        },
      ),
    );
  }
}

