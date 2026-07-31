import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';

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
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SecureappsTokens.radiusMd),
      child: Container(
        padding: const EdgeInsets.all(SecureappsTokens.space4),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(SecureappsTokens.radiusMd),
          border: Border(
            top: BorderSide(color: color, width: 3),
            left: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3)),
            right: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3)),
            bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const Spacer(),
              ],
            ),
            const SizedBox(height: SecureappsTokens.space2),
            Text(
              value,
              style: SecureappsTypography.displayLg(color: color),
            ),
            const SizedBox(height: SecureappsTokens.space1),
            Text(
              label,
              style: SecureappsTypography.bodySm(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
