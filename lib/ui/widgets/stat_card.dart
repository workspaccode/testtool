import 'package:flutter/material.dart';

import '../theme/macos_tokens.dart';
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(MacosTokens.radiusLg),
      child: Container(
        padding: const EdgeInsets.all(MacosTokens.space4),
        decoration: BoxDecoration(
          color: MacosContentBg.surface(context),
          borderRadius: BorderRadius.circular(MacosTokens.radiusLg),
          border: Border.all(color: MacosHairline.of(context)),
          boxShadow: MacosTokens.cardShadow(context),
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
            const SizedBox(height: MacosTokens.space2),
            Text(
              value,
              style: SecureappsTypography.displayLg(color: color),
            ),
            const SizedBox(height: MacosTokens.space1),
            Text(
              label,
              style: SecureappsTypography.bodySm(color: 
                  MacosText.secondary(context)),
            ),
          ],
        ),
      ),
    );
  }
}