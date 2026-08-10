import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../domain/models/vulnerability.dart';
import '../../../state/ai_providers.dart';
import '../../../theme/macos_tokens.dart';
import '../../../theme/typography.dart';
import '../../../widgets/code_block.dart';
import '../../../widgets/severity_badge.dart';

class CveDetailPanel extends ConsumerStatefulWidget {
  const CveDetailPanel({super.key, required this.finding});
  final Vulnerability finding;

  @override
  ConsumerState<CveDetailPanel> createState() => _CveDetailPanelState();
}

class _CveDetailPanelState extends ConsumerState<CveDetailPanel> {
  late final ScrollController _scrollController;

  Vulnerability get finding => widget.finding;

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

  String _formatForCopy() {
    final buf = StringBuffer();
    buf.writeln('[${finding.ruleId}] ${finding.title}');
    buf.writeln('Severity: ${finding.severity.name.toUpperCase()}'
        '${finding.cvssScore != null ? ' (CVSS ${finding.cvssScore!.toStringAsFixed(1)})' : ''}');
    buf.writeln('Category: ${finding.category.name.toUpperCase()}'
        ' · Scanner: ${finding.scannerName}');
    if (finding.cveId != null) buf.writeln('CVE: ${finding.cveId}');
    if (finding.cweId != null) buf.writeln('CWE: ${finding.cweId}');
    if (finding.affectedPackage != null) {
      buf.writeln('Package: ${finding.affectedPackage}'
          '@${finding.affectedVersion ?? "?"}'
          '${finding.fixedVersion != null ? " → fixed in ${finding.fixedVersion}" : ""}');
    }
    if (finding.location != null) {
      final loc = finding.location!;
      buf.write('Location: ${loc.filePath}');
      if (loc.startLine != null) {
        buf.write(':${loc.startLine}');
        if (loc.startColumn != null) buf.write(':${loc.startColumn}');
      }
      buf.writeln();
    }
    buf.writeln();
    buf.writeln('Description:');
    buf.writeln(finding.description);
    if (finding.evidence?.snippet != null) {
      buf.writeln();
      buf.writeln('Evidence:');
      buf.writeln(finding.evidence!.snippet);
    }
    if (finding.remediation != null) {
      buf.writeln();
      buf.writeln('Remediation:');
      buf.writeln(finding.remediation);
    }
    if (finding.references.isNotEmpty) {
      buf.writeln();
      buf.writeln('References:');
      for (final r in finding.references) {
        buf.writeln('  - $r');
      }
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: MacosContentBg.of(context),
      child: Scrollbar(
        controller: _scrollController,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(
              horizontal: 32, vertical: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
                maxWidth: MacosTokens.contentMaxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SeverityBadge(severity: finding.severity),
                    const SizedBox(width: 8),
                    if (finding.cvssScore != null)
                      Text(
                        'CVSS ${finding.cvssScore!.toStringAsFixed(1)}',
                        style: SecureappsTypography.codeSm(color: 
                            MacosText.secondary(context)),
                      ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Copy finding (with file:line)',
                      icon: const Icon(Icons.copy_outlined, size: 18),
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: _formatForCopy()));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Finding copied to clipboard'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Ask AI about this finding',
                      icon: const Icon(Icons.auto_awesome, size: 18),
                      onPressed: () {
                        final text = _formatForCopy();
                        ref.read(errorContextProvider.notifier).state =
                            'Analyze this finding:\n$text';
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Finding sent to AI — open AI tab'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: MacosContentBg.surfaceAlt(context),
                          borderRadius:
                              BorderRadius.circular(MacosTokens.radiusXs),
                        ),
                        child: Text(
                          finding.ruleId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SecureappsTypography.codeSm(color: 
                              MacosText.secondary(context)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SelectableText(
                  finding.title,
                  style: SecureappsTypography.headingLg(color: 
                      MacosText.primary(context)),
                ),
                const SizedBox(height: 20),
                if (finding.affectedPackage != null) _packageBox(context),
                if (finding.location != null) _locationBox(context),
                const SizedBox(height: 20),
                _section(context, 'Description', finding.description),
                if (finding.evidence?.snippet != null) ...[
                  const SizedBox(height: 20),
                  Text('Evidence',
                      style: SecureappsTypography.headingSm(color: 
                          MacosText.primary(context))),
                  const SizedBox(height: 8),
                  CodeBlock(
                    code: finding.evidence!.snippet!,
                    title: finding.location?.filePath,
                    startLineNumber: finding.location?.startLine ?? 1,
                  ),
                ],
                if (finding.remediation != null) ...[
                  const SizedBox(height: 20),
                  _section(context, 'Remediation', finding.remediation!),
                ],
                if (finding.cweId != null) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: MacosContentBg.surfaceAlt(context),
                          borderRadius:
                              BorderRadius.circular(MacosTokens.radiusXs),
                        ),
                        child: Text(
                          finding.cweId!,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: MacosText.secondary(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (finding.references.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text('References',
                      style: SecureappsTypography.headingSm(color: 
                          MacosText.primary(context))),
                  const SizedBox(height: 8),
                  ...finding.references.map(_refLink),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _packageBox(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: MacosContentBg.surface(context),
        borderRadius: BorderRadius.circular(MacosTokens.radiusMd),
        border: Border.all(color: MacosHairline.of(context)),
      ),
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Package',
                    style: TextStyle(
                        color: MacosText.secondary(context), fontSize: 11)),
                SelectableText(
                  '${finding.affectedPackage} @ ${finding.affectedVersion ?? "?"}',
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ],
            ),
          ),
          if (finding.fixedVersion != null) ...[
            const Icon(Icons.arrow_forward),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fixed in',
                    style: TextStyle(
                        color: MacosText.secondary(context), fontSize: 11)),
                SelectableText(
                  finding.fixedVersion!,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: MacosTokens.low,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _locationBox(BuildContext context) {
    final loc = finding.location!;
    final ref = StringBuffer(loc.filePath);
    if (loc.startLine != null) {
      ref.write(':${loc.startLine}');
      if (loc.startColumn != null) ref.write(':${loc.startColumn}');
    }
    return Container(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: MacosContentBg.surface(context),
        borderRadius: BorderRadius.circular(MacosTokens.radiusMd),
        border: Border.all(color: MacosHairline.of(context)),
      ),
      child: Row(
        children: [
          const Icon(Icons.code, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Location',
                    style: TextStyle(
                        color: MacosText.secondary(context), fontSize: 11)),
                SelectableText(
                  ref.toString(),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy path',
            icon: const Icon(Icons.copy, size: 16),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: ref.toString()));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Path copied'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: SecureappsTypography.headingSm(color: 
                MacosText.primary(context))),
        const SizedBox(height: 8),
        SelectableText(body,
            style: SecureappsTypography.bodyLg(color: 
                MacosText.primary(context))),
      ],
    );
  }

  Widget _refLink(String url) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        onTap: () =>
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        child: Row(
          children: [
            const Icon(Icons.open_in_new, size: 14),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                url,
                style: const TextStyle(
                  decoration: TextDecoration.underline,
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}