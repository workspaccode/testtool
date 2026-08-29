import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../theme/typography.dart';

/// Dense stat tile for dashboards: icon + mono value + label.
/// Color drives the icon only — the value stays primary so numbers read.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space4),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: AppColors.hairline(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const Spacer(),
              ],
            ),
            const SizedBox(height: AppTokens.space2),
            Text(
              value,
              style: SecureappsTypography.headingXl(
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: AppTokens.space1),
            Text(
              label.toUpperCase(),
              style: SecureappsTypography.labelSm(
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
