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
import '../../theme/app_tokens.dart';
import '../../theme/typography.dart';
import '../../widgets/app_title_bar.dart';
import 'widgets/cve_detail_panel.dart';
import 'widgets/finding_tile.dart';

class EscapeIntent extends Intent {
  const EscapeIntent();
}

class SearchIntent extends Intent {
  const SearchIntent();
}

/// A domain bucket + its findings, used to drive the macOS sidebar.
class _DomainGroup {
  _DomainGroup(this.domain, this.findings);
  final FindingDomain domain;
  final List<Vulnerability> findings;

  int countBySeverity(Severity s) =>
      findings.where((f) => f.severity == s).length;

  bool get hasCritical => findings.any((f) => f.severity == Severity.critical);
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
  FindingDomain? _domainFilter;
  String _search = '';

  late final ScrollController _listScroll;
  late final ScrollController _sidebarScroll;
  late final FocusNode _searchFocus;

  @override
  void initState() {
    super.initState();
    _listScroll = ScrollController();
    _sidebarScroll = ScrollController();
    _searchFocus = FocusNode();
  }

  @override
  void dispose() {
    _listScroll.dispose();
    _sidebarScroll.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<Vulnerability> _applyFilters(List<Vulnerability> all) {
    var f = all;
    if (_domainFilter != null) {
      f = f
          .where((v) => FindingTag.fromVulnerability(v).domain == _domainFilter)
          .toList();
    }
    if (_severityFilter != null) {
      f = f.where((v) => v.severity == _severityFilter).toList();
    }
    if (_tagFilter != null) {
      f = f
          .where((v) => FindingTag.fromVulnerability(v) == _tagFilter)
          .toList();
    }
    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      f = f
          .where(
            (v) =>
                v.title.toLowerCase().contains(q) ||
                v.ruleId.toLowerCase().contains(q) ||
                (v.affectedPackage?.toLowerCase().contains(q) ?? false) ||
                (v.location?.filePath.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }
    f.sort((a, b) => b.severity.score.compareTo(a.severity.score));
    return f;
  }

  Map<FindingTag, int> _countTags(List<Vulnerability> findings) {
    final m = <FindingTag, int>{};
    for (final f in findings) {
      final t = FindingTag.fromVulnerability(f);
      m[t] = (m[t] ?? 0) + 1;
    }
    return m;
  }

  List<_DomainGroup> _buildDomainGroups(List<Vulnerability> all) {
    final byDomain = <FindingDomain, List<Vulnerability>>{};
    for (final f in all) {
      final d = FindingTag.fromVulnerability(f).domain;
      byDomain.putIfAbsent(d, () => []).add(f);
    }
    final groups = <_DomainGroup>[];
    for (final d in FindingDomain.values) {
      final list = byDomain[d] ?? const [];
      if (list.isEmpty) continue;
      list.sort((a, b) => b.severity.score.compareTo(a.severity.score));
      groups.add(_DomainGroup(d, list));
    }
    // Security first, then runtime, license, quality.
    groups.sort((a, b) {
      const order = {
        FindingDomain.security: 0,
        FindingDomain.runtime: 1,
        FindingDomain.license: 2,
        FindingDomain.quality: 3,
      };
      return (order[a.domain] ?? 9).compareTo(order[b.domain] ?? 9);
    });
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(latestResultProvider);
    if (result == null) {
      return _emptyShell(context);
    }

    final all = result.findings;
    final domainGroups = _buildDomainGroups(all);
    final filtered = _applyFilters(all);
    final counts = result.counts;
    final tagCounts = _countTags(
      _domainFilter == null
          ? all
          : all
                .where(
                  (v) =>
                      FindingTag.fromVulnerability(v).domain == _domainFilter,
                )
                .toList(),
    );

    final searchIntent = const SearchIntent();
    final escapeIntent = const EscapeIntent();

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.escape): escapeIntent,
        SingleActivator(
          LogicalKeyboardKey.keyF,
          control: !Platform.isMacOS,
          meta: Platform.isMacOS,
        ): searchIntent,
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
              _searchFocus.requestFocus();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: AppColors.window(context),
            body: Column(
              children: [
                _titleBar(context, result),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompact = constraints.maxWidth < 900.0;

                      // Sidebar + list + detail (three-pane on wide screens).
                      if (!isCompact) {
                        return Row(
                          children: [
                            _sidebar(context, domainGroups, counts, tagCounts),
                            Container(
                              width: 1,
                              color: AppColors.hairline(context),
                            ),
                            _findingsList(context, filtered),
                            Container(
                              width: 1,
                              color: AppColors.hairline(context),
                            ),
                            Expanded(
                              child: _selected == null
                                  ? _detailEmpty(context)
                                  : CveDetailPanel(finding: _selected!),
                            ),
                          ],
                        );
                      }

                      // Compact: sidebar collapses, detail overlays.
                      if (_selected != null) {
                        return Stack(
                          children: [
                            CveDetailPanel(finding: _selected!),
                            Positioned(
                              top: 12,
                              left: 12,
                              child: CircleAvatar(
                                backgroundColor: AppColors.surface(context),
                                child: IconButton(
                                  icon: const Icon(Icons.arrow_back),
                                  onPressed: () =>
                                      setState(() => _selected = null),
                                  tooltip: 'Back to findings list',
                                ),
                              ),
                            ),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          _sidebar(
                            context,
                            domainGroups,
                            counts,
                            tagCounts,
                            compact: true,
                          ),
                          Container(
                            width: 1,
                            color: AppColors.hairline(context),
                          ),
                          Expanded(child: _findingsList(context, filtered)),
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

  // ── Title bar (shared chrome + results chips) ────────────────────────
  Widget _titleBar(BuildContext context, ScanResult result) {
    final activeEngines = result.outcomes
        .where((o) => o.status != ScannerStatus.skipped)
        .length;
    final totalEngines = result.outcomes.length;
    final isPartial = activeEngines < totalEngines;

    Widget chip(String text, Color color, Color bg, Color border) => Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Text(text, style: SecureappsTypography.labelSm(color: color)),
    );

    return AppTitleBar(
      title: 'Results',
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, size: 18),
        tooltip: 'Back',
        onPressed: () => context.go('/'),
      ),
      breadcrumb: [
        const SizedBox(width: AppTokens.space2),
        chip(
          '${result.findings.length} findings',
          AppColors.textSecondary(context),
          AppColors.surfaceAlt(context),
          AppColors.hairline(context),
        ),
        if (isPartial) ...[
          const SizedBox(width: AppTokens.space2),
          chip(
            'Partial · $activeEngines/$totalEngines engines',
            AppColors.severity(context, Severity.high),
            AppColors.severitySurface(context, Severity.high),
            AppColors.severityBorder(context, Severity.high),
          ),
        ],
      ],
      actions: [
        IconButton(
          tooltip: 'Open Inspector',
          icon: const Icon(Icons.analytics_outlined, size: 18),
          onPressed: () => context.push('/inspector'),
        ),
        PopupMenuButton<String>(
          tooltip: 'Export',
          icon: const Icon(Icons.download, size: 18),
          onSelected: (format) => _export(context, result, format),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'json', child: Text('Export JSON')),
            PopupMenuItem(
              value: 'sarif',
              child: Text('Export SARIF (VS Code)'),
            ),
            PopupMenuItem(value: 'html', child: Text('Export HTML')),
          ],
        ),
      ],
    );
  }

  // ── Sidebar (macOS Mail / Xcode inspector style) ────────────────────
  Widget _sidebar(
    BuildContext context,
    List<_DomainGroup> groups,
    SeverityCounts counts,
    Map<FindingTag, int> tagCounts, {
    bool compact = false,
  }) {
    final width = compact
        ? AppTokens.sidebarWidthCompact
        : AppTokens.sidebarWidth;

    return Container(
      width: width,
      color: AppColors.sidebar(context),
      child: Scrollbar(
        controller: _sidebarScroll,
        thumbVisibility: true,
        child: ListView(
          controller: _sidebarScroll,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          children: [
            // All findings row
            _sidebarHeader(context),
            const SizedBox(height: 8),
            _allRow(context, counts),
            const SizedBox(height: 16),
            _sectionLabel(context, 'DOMAINS'),
            const SizedBox(height: 6),
            for (final g in groups) ...[
              _domainRow(context, g),
              const SizedBox(height: 2),
            ],
            const SizedBox(height: 16),
            _sectionLabel(context, 'SEVERITY'),
            const SizedBox(height: 6),
            _severityRow(context, Severity.critical, counts.critical),
            _severityRow(context, Severity.high, counts.high),
            _severityRow(context, Severity.medium, counts.medium),
            _severityRow(context, Severity.low, counts.low),
            _severityRow(context, Severity.info, counts.info),
            if (tagCounts.isNotEmpty) ...[
              const SizedBox(height: 16),
              _sectionLabel(context, 'CATEGORIES'),
              const SizedBox(height: 6),
              for (final entry
                  in (tagCounts.entries.toList()
                    ..sort((a, b) => b.value.compareTo(a.value)))) ...[
                _tagRow(context, entry.key, entry.value),
                const SizedBox(height: 2),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _sidebarHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        'Findings',
        style: SecureappsTypography.headingSm(
          color: AppColors.textPrimary(context),
        ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Text(
        text,
        style: SecureappsTypography.labelSm(
          color: AppColors.textTertiary(context),
        ),
      ),
    );
  }

  Widget _allRow(BuildContext context, SeverityCounts counts) {
    final total = counts.total;
    final active =
        _domainFilter == null && _severityFilter == null && _tagFilter == null;
    return _sidebarRow(
      context: context,
      selected: active,
      icon: Icons.inbox_outlined,
      iconColor: AppColors.accent(context),
      label: 'All Findings',
      count: total,
      onTap: () => setState(() {
        _domainFilter = null;
        _severityFilter = null;
        _tagFilter = null;
      }),
    );
  }

  Widget _domainRow(BuildContext context, _DomainGroup g) {
    final selected = _domainFilter == g.domain;
    return _sidebarRow(
      context: context,
      selected: selected,
      icon: g.domain.icon,
      iconColor: AppColors.domainSeverity(context, g.domain),
      label: g.domain.label,
      count: g.findings.length,
      trailingBadge: g.hasCritical
          ? _DotBadge(color: AppColors.severity(context, Severity.critical))
          : null,
      onTap: () => setState(() {
        _domainFilter = selected ? null : g.domain;
        _severityFilter = null;
        _tagFilter = null;
      }),
    );
  }

  Widget _severityRow(BuildContext context, Severity sev, int count) {
    final selected = _severityFilter == sev;
    final color = AppColors.severity(context, sev);
    return _sidebarRow(
      context: context,
      selected: selected,
      icon: _severityIcon(sev),
      iconColor: color,
      label: sev.name[0].toUpperCase() + sev.name.substring(1),
      count: count,
      dimmed: count == 0,
      onTap: count == 0
          ? null
          : () => setState(() {
              _severityFilter = selected ? null : sev;
              _tagFilter = null;
            }),
    );
  }

  Widget _tagRow(BuildContext context, FindingTag tag, int count) {
    final selected = _tagFilter == tag;
    return _sidebarRow(
      context: context,
      selected: selected,
      icon: tag.icon,
      iconColor: tag.color,
      label: tag.label,
      count: count,
      onTap: () => setState(() {
        _tagFilter = selected ? null : tag;
        _severityFilter = null;
      }),
    );
  }

  Widget _sidebarRow({
    required BuildContext context,
    required bool selected,
    required IconData icon,
    required Color iconColor,
    required String label,
    required int count,
    Widget? trailingBadge,
    bool dimmed = false,
    VoidCallback? onTap,
  }) {
    final bg = selected
        ? AppColors.accent(context).withValues(alpha: 0.18)
        : Colors.transparent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Opacity(
        opacity: dimmed ? 0.45 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SecureappsTypography.labelMd(
                    color: selected
                        ? AppColors.accent(context)
                        : AppColors.textPrimary(context),
                  ),
                ),
              ),
              if (trailingBadge != null) ...[
                trailingBadge,
                const SizedBox(width: 6),
              ],
              Text(
                '$count',
                style: SecureappsTypography.labelSm(
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _severityIcon(Severity s) {
    switch (s) {
      case Severity.critical:
        return Icons.priority_high;
      case Severity.high:
        return Icons.warning_amber;
      case Severity.medium:
        return Icons.error_outline;
      case Severity.low:
        return Icons.info_outline;
      case Severity.info:
        return Icons.remove_circle_outline;
    }
  }

  // ── Findings list (middle pane) ────────────────────────────────────
  Widget _findingsList(BuildContext context, List<Vulnerability> findings) {
    final width = 380.0;
    return SizedBox(
      width: width,
      child: Column(
        children: [
          _searchBar(context),
          Container(height: 1, color: AppColors.hairline(context)),
          if (findings.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.filter_alt_off_outlined,
                        size: 40,
                        color: AppColors.textTertiary(context),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No findings match filters',
                        style: SecureappsTypography.bodyMd(
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => setState(() {
                          _domainFilter = null;
                          _severityFilter = null;
                          _tagFilter = null;
                          _search = '';
                        }),
                        child: const Text('Clear filters'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: Scrollbar(
                controller: _listScroll,
                thumbVisibility: true,
                child: ListView.builder(
                  controller: _listScroll,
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
        ],
      ),
    );
  }

  Widget _searchBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: AppColors.sidebar(context),
      child: TextField(
        focusNode: _searchFocus,
        style: SecureappsTypography.bodyMd(
          color: AppColors.textPrimary(context),
        ),
        decoration: InputDecoration(
          prefixIcon: Icon(
            Icons.search,
            size: 18,
            color: AppColors.textTertiary(context),
          ),
          hintText: 'Filter findings',
          hintStyle: SecureappsTypography.bodyMd(
            color: AppColors.textTertiary(context),
          ),
          filled: true,
          fillColor: AppColors.surfaceAlt(context),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            borderSide: BorderSide(color: AppColors.hairline(context)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            borderSide: BorderSide(color: AppColors.hairline(context)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            borderSide: BorderSide(
              color: AppColors.accent(context),
              width: 1.5,
            ),
          ),
        ),
        onChanged: (v) => setState(() => _search = v),
      ),
    );
  }

  Widget _detailEmpty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.task_alt,
              size: 64,
              color: AppColors.textTertiary(context),
            ),
            const SizedBox(height: 16),
            Text(
              'Select a finding',
              style: SecureappsTypography.headingMd(
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose an item from the list to inspect its details, evidence, and remediation.',
              textAlign: TextAlign.center,
              style: SecureappsTypography.bodyMd(
                color: AppColors.textTertiary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyShell(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.window(context),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        title: const Text('Results'),
        backgroundColor: AppColors.sidebar(context),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.folder_off_outlined,
                size: 64,
                color: AppColors.textTertiary(context),
              ),
              const SizedBox(height: 16),
              Text(
                'No scan run yet',
                style: SecureappsTypography.headingMd(
                  color: AppColors.textSecondary(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Drop a project on the home screen to start a scan.',
                style: SecureappsTypography.bodyMd(
                  color: AppColors.textTertiary(context),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => context.go('/'),
                icon: const Icon(Icons.home_outlined),
                label: const Text('Go to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _export(
    BuildContext context,
    ScanResult result,
    String format,
  ) async {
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
        content = const JsonEncoder.withIndent(
          '  ',
        ).convert(JsonExporter.export(result));
      case 'sarif':
        content = const JsonEncoder.withIndent(
          '  ',
        ).convert(SarifExporter.export(result));
      case 'html':
        content = HtmlExporter.export(result);
      default:
        return;
    }
    await File(path).writeAsString(content);
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Saved to $path')));
  }
}

class _DotBadge extends StatelessWidget {
  const _DotBadge({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
