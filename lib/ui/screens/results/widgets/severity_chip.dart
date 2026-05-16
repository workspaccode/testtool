import 'package:flutter/material.dart';

import '../../../../domain/models/severity.dart';

class SeverityChip extends StatelessWidget {
  const SeverityChip({super.key, required this.severity, this.count});
  final Severity severity;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final color = Color(severity.colorValue);
    final label = count == null
        ? severity.name.toUpperCase()
        : '${severity.name.toUpperCase()} · $count';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
