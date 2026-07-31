import 'package:flutter/material.dart';

import '../../domain/models/severity.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';

class SeverityBadge extends StatelessWidget {
  const SeverityBadge({
    super.key,
    required this.severity,
    this.count,
    this.compact = false,
  });

  final Severity severity;
  final int? count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = Color(severity.colorValue);
    final surfaceColor = color.withValues(alpha: 0.1);
    final borderColor = color.withValues(alpha: 0.3);

    if (compact) {
      return Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: SecureappsTokens.space2,
        vertical: SecureappsTokens.space1,
      ),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(SecureappsTokens.radiusXs),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: SecureappsTokens.space1),
          Text(
            count != null ? '${severity.name.toUpperCase()} ($count)' : severity.name.toUpperCase(),
            style: SecureappsTypography.labelSm(color: color),
          ),
        ],
      ),
    );
  }
}
