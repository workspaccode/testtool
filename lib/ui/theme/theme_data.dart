import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colors.dart';
import 'tokens.dart';

class SecureappsTheme {
  static ThemeData light() {
    final base = FlexThemeData.light(
      scheme: FlexScheme.deepPurple,
      useMaterial3: true,
      scaffoldBackground: const Color(0xFFE8E8E8),
      surface: Colors.white,
      subThemesData: const FlexSubThemesData(
        defaultRadius: SecureappsTokens.radiusMd,
        inputDecoratorRadius: SecureappsTokens.radiusMd,
        cardRadius: SecureappsTokens.radiusMd,
        dialogRadius: SecureappsTokens.radiusLg,
        elevatedButtonRadius: SecureappsTokens.radiusSm,
        outlinedButtonRadius: SecureappsTokens.radiusSm,
        textButtonRadius: SecureappsTokens.radiusSm,
      ),
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      textTheme: GoogleFonts.ibmPlexSansTextTheme(base.textTheme),
    );
  }

  static ThemeData dark() {
    final base = FlexThemeData.dark(
      scheme: FlexScheme.deepPurple,
      useMaterial3: true,
      scaffoldBackground: SecureappsColors.slate900,
      surface: SecureappsColors.slate800,
      subThemesData: const FlexSubThemesData(
        defaultRadius: SecureappsTokens.radiusMd,
        inputDecoratorRadius: SecureappsTokens.radiusMd,
        cardRadius: SecureappsTokens.radiusMd,
        dialogRadius: SecureappsTokens.radiusLg,
        elevatedButtonRadius: SecureappsTokens.radiusSm,
        outlinedButtonRadius: SecureappsTokens.radiusSm,
        textButtonRadius: SecureappsTokens.radiusSm,
      ),
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      textTheme: GoogleFonts.ibmPlexSansTextTheme(base.textTheme),
    );
  }
}
