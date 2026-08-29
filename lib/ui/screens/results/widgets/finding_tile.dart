import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/finding_tag.dart';
import '../../../../domain/models/vulnerability.dart';
import '../../../state/ai_providers.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';
import 'severity_chip.dart';
import 'tag_pill.dart';

class FindingTile extends ConsumerStatefulWidget {
  const FindingTile({
    super.key,
    required this.finding,
    required this.selected,
    required this.onTap,
  });
  final Vulnerability finding;
  final bool selected;
  final VoidCallback onTap;

  @override
  ConsumerState<FindingTile> createState() => _FindingTileState();
}

class _FindingTileState extends ConsumerState<FindingTile> {
  bool _isHovered = false;

  String _formatForCopy() {
    final buf = StringBuffer();
    buf.writeln('[${widget.finding.ruleId}] ${widget.finding.title}');
    buf.writeln(
      'Severity: ${widget.finding.severity.name.toUpperCase()}'
      '${widget.finding.cvssScore != null ? ' (CVSS ${widget.finding.cvssScore!.toStringAsFixed(1)})' : ''}',
    );
    buf.writeln(
      'Category: ${widget.finding.category.name.toUpperCase()}'
      ' · Scanner: ${widget.finding.scannerName}',
    );
    if (widget.finding.location != null) {
      final loc = widget.finding.location!;
      buf.write('Location: ${loc.filePath}');
      if (loc.startLine != null) {
        buf.write(':${loc.startLine}');
      }
      buf.writeln();
    }
    buf.writeln();
    buf.writeln('Description:');
    buf.writeln(widget.finding.description);
    return buf.toString();
  }

  void _showContextMenu(BuildContext context, Offset position) {
    final loc = widget.finding.location;
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx,
        position.dy,
      ),
      items: <PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'copy_details',
          child: Row(
            children: [
              Icon(Icons.copy_outlined, size: 16),
              SizedBox(width: 8),
              Text('Copy details'),
            ],
          ),
        ),
        if (loc != null)
          const PopupMenuItem<String>(
            value: 'copy_path',
            child: Row(
              children: [
                Icon(Icons.code, size: 16),
                SizedBox(width: 8),
                Text('Copy file path'),
              ],
            ),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'ask_ai',
          child: Row(
            children: [
              Icon(Icons.auto_awesome, size: 16),
              SizedBox(width: 8),
              Text('Ask AI about finding'),
            ],
          ),
        ),
      ],
    ).then((value) async {
      if (value == null) return;
      if (value == 'copy_details') {
        await Clipboard.setData(ClipboardData(text: _formatForCopy()));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Finding details copied to clipboard'),
            duration: Duration(seconds: 1),
          ),
        );
      } else if (value == 'copy_path' && loc != null) {
        final refStr = StringBuffer(loc.filePath);
        if (loc.startLine != null) {
          refStr.write(':${loc.startLine}');
        }
        await Clipboard.setData(ClipboardData(text: refStr.toString()));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File path copied'),
            duration: Duration(seconds: 1),
          ),
        );
      } else if (value == 'ask_ai') {
        ref.read(errorContextProvider.notifier).state =
            'Analyze this finding:\n${_formatForCopy()}';
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Finding sent to AI — open AI tab'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSelected = widget.selected;
    final domain = FindingTag.fromVulnerability(widget.finding).domain;
    final domainColor = AppColors.domainSeverity(context, domain);

    final bgColor = isSelected
        ? AppColors.accent(context).withValues(alpha: 0.14)
        : (_isHovered ? AppColors.surfaceAlt(context) : Colors.transparent);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onSecondaryTapDown: (details) =>
            _showContextMenu(context, details.globalPosition),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bgColor,
            border: Border(
              bottom: BorderSide(color: AppColors.hairline(context)),
              left: BorderSide(
                color: isSelected ? domainColor : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SeverityChip(severity: widget.finding.severity),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.finding.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: SecureappsTypography.bodyLg(
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TagPill(
                          tag: FindingTag.fromVulnerability(widget.finding),
                          compact: true,
                        ),
                        _meta(context, widget.finding.ruleId, Icons.tag),
                        if (widget.finding.affectedPackage != null)
                          _meta(
                            context,
                            '${widget.finding.affectedPackage}@${widget.finding.affectedVersion ?? "?"}',
                            Icons.inventory_2_outlined,
                          ),
                        if (widget.finding.location != null)
                          _meta(
                            context,
                            '${widget.finding.location!.filePath}:${widget.finding.location!.startLine ?? "?"}',
                            Icons.code,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _meta(BuildContext context, String text, IconData icon) {
    final c = AppColors.textSecondary(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: c),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SecureappsTypography.bodySm(color: c),
          ),
        ),
      ],
    );
  }
}
