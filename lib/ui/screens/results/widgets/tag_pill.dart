import 'package:flutter/material.dart';

import '../../../../domain/models/finding_tag.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';

class TagPill extends StatelessWidget {
  const TagPill({
    super.key,
    required this.tag,
    this.count,
    this.compact = false,
  });
  final FindingTag tag;
  final int? count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final padding = compact
        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
        : const EdgeInsets.symmetric(horizontal: 8, vertical: 3);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tag.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTokens.radiusXs),
        border: Border.all(color: tag.color.withValues(alpha: 0.3), width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tag.icon, size: compact ? 10 : 11, color: tag.color),
          SizedBox(width: compact ? 3 : 4),
          Text(
            count == null ? tag.label : '${tag.label} · $count',
            style: SecureappsTypography.labelSm(color: tag.color),
          ),
        ],
      ),
    );
  }
}
