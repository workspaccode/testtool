import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../theme/typography.dart';

/// Convenience wrapper for monospace text so screens never hand-roll
/// `fontFamily: 'monospace'` again. Use inline for identifiers, paths,
/// package names, and log lines.
class Mono extends StatelessWidget {
  const Mono(this.data, {super.key, this.color, this.small = false});

  final String data;
  final Color? color;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final effective = color ?? AppColors.textPrimary(context);
    return Text(
      data,
      style: small
          ? SecureappsTypography.codeSm(color: effective)
          : SecureappsTypography.codeMd(color: effective),
    );
  }
}
