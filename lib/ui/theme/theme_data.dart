import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'macos_tokens.dart';

class SecureappsTheme {
  static ThemeData light() {
    final base = FlexThemeData.light(
      scheme: FlexScheme.deepPurple,
      useMaterial3: true,
      scaffoldBackground: MacosTokens.lightWindowBg,
      surface: MacosTokens.lightSurface,
      subThemesData: const FlexSubThemesData(
        defaultRadius: MacosTokens.radiusMd,
        inputDecoratorRadius: MacosTokens.radiusMd,
        cardRadius: MacosTokens.radiusLg,
        dialogRadius: MacosTokens.radiusXl,
        elevatedButtonRadius: MacosTokens.radiusSm,
        outlinedButtonRadius: MacosTokens.radiusSm,
        textButtonRadius: MacosTokens.radiusSm,
      ),
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      textTheme: GoogleFonts.ibmPlexSansTextTheme(base.textTheme),
      colorScheme: base.colorScheme.copyWith(
        // macOS-style system blue accent
        primary: MacosTokens.accent,
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFD6E4FF),
        onPrimaryContainer: const Color(0xFF002A66),
      ),
    );
  }

  static ThemeData dark() {
    final base = FlexThemeData.dark(
      scheme: FlexScheme.deepPurple,
      useMaterial3: true,
      scaffoldBackground: MacosTokens.darkWindowBg,
      surface: MacosTokens.darkSurface,
      subThemesData: const FlexSubThemesData(
        defaultRadius: MacosTokens.radiusMd,
        inputDecoratorRadius: MacosTokens.radiusMd,
        cardRadius: MacosTokens.radiusLg,
        dialogRadius: MacosTokens.radiusXl,
        elevatedButtonRadius: MacosTokens.radiusSm,
        outlinedButtonRadius: MacosTokens.radiusSm,
        textButtonRadius: MacosTokens.radiusSm,
      ),
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      textTheme: GoogleFonts.ibmPlexSansTextTheme(base.textTheme),
      colorScheme: base.colorScheme.copyWith(
        primary: MacosTokens.accent,
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFF0A3A78),
        onPrimaryContainer: const Color(0xFFB8D6FF),
        surface: MacosTokens.darkSurface,
        onSurface: MacosTokens.darkTextPrimary,
        onSurfaceVariant: MacosTokens.darkTextSecondary,
        outline: MacosTokens.darkHairlineStrong,
        outlineVariant: MacosTokens.darkHairline,
      ),
    );
  }
}