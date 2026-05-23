import 'package:flutter/material.dart';

import '../../../../domain/models/finding_tag.dart';

class TagPill extends StatelessWidget {
  const TagPill({super.key, required this.tag, this.count, this.compact = false});
  final FindingTag tag;
  final int? count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final padding = compact
        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
        : const EdgeInsets.symmetric(horizontal: 10, vertical: 4);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tag.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tag.color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tag.icon, size: compact ? 10 : 12, color: tag.color),
          SizedBox(width: compact ? 3 : 5),
          Text(
            count == null ? tag.label : '${tag.label} · $count',
            style: TextStyle(
              color: tag.color,
              fontWeight: FontWeight.w600,
              fontSize: compact ? 10 : 11,
            ),
          ),
        ],
      ),
    );
  }
}
