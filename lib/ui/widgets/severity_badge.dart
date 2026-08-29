import 'package:flutter/material.dart';

import '../../domain/models/severity.dart';
import '../theme/app_tokens.dart';
import '../theme/typography.dart';

/// Severity pill with dot, or a compact dot when [compact]. Colors come from
/// the single palette in [AppColors.severity].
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
    final color = AppColors.severity(context, severity);

    if (compact) {
      return Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2,
        vertical: AppTokens.space1,
      ),
      decoration: BoxDecoration(
        color: AppColors.severitySurface(context, severity),
        borderRadius: BorderRadius.circular(AppTokens.radiusXs),
        border: Border.all(color: AppColors.severityBorder(context, severity)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppTokens.space1),
          Text(
            count != null
                ? '${severity.name.toUpperCase()} ($count)'
                : severity.name.toUpperCase(),
            style: SecureappsTypography.labelSm(color: color),
          ),
        ],
      ),
    );
  }
}
