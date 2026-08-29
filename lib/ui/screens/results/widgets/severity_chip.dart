import 'package:flutter/material.dart';

import '../../../../domain/models/severity.dart';
import '../../../theme/app_tokens.dart';
import '../../../theme/typography.dart';

class SeverityChip extends StatelessWidget {
  const SeverityChip({super.key, required this.severity, this.count});
  final Severity severity;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.severity(context, severity);
    final label = count == null
        ? severity.name.toUpperCase()
        : '${severity.name.toUpperCase()} · $count';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.severitySurface(context, severity),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(
          color: AppColors.severityBorder(context, severity),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: SecureappsTypography.labelSm(color: color)),
        ],
      ),
    );
  }
}
