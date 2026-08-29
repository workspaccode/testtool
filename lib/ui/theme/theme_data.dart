import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_tokens.dart';

/// Security-ops theme. Built on flex_color_scheme for component shaping only;
/// every color slot we care about is overridden from [AppTokens] so the
/// GitHub-dark charcoal palette is authoritative in both modes.
class SecureappsTheme {
  static ThemeData light() {
    final base = FlexThemeData.light(
      scheme: FlexScheme.blue,
      useMaterial3: true,
      scaffoldBackground: AppTokens.lightWindowBg,
      surface: AppTokens.lightSurface,
      subThemesData: const FlexSubThemesData(
        defaultRadius: AppTokens.radiusMd,
        inputDecoratorRadius: AppTokens.radiusSm,
        cardRadius: AppTokens.radiusLg,
        dialogRadius: AppTokens.radiusXl,
        popupMenuRadius: AppTokens.radiusLg,
        tooltipRadius: AppTokens.radiusSm,
        elevatedButtonRadius: AppTokens.radiusSm,
        outlinedButtonRadius: AppTokens.radiusSm,
        textButtonRadius: AppTokens.radiusSm,
      ),
      visualDensity: VisualDensity.compact,
    );

    return base.copyWith(
      textTheme: GoogleFonts.ibmPlexSansTextTheme(base.textTheme),
      colorScheme: base.colorScheme.copyWith(
        primary: AppTokens.accentLight,
        onPrimary: AppTokens.onAccent,
        primaryContainer: const Color(0xFFD6E4FF),
        onPrimaryContainer: const Color(0xFF002A66),
        surface: AppTokens.lightSurface,
        surfaceContainerHighest: AppTokens.lightSurfaceAlt,
        onSurface: AppTokens.lightTextPrimary,
        onSurfaceVariant: AppTokens.lightTextSecondary,
        outline: AppTokens.lightHairlineStrong,
        outlineVariant: AppTokens.lightHairline,
        error: AppTokens.criticalLight,
      ),
    );
  }

  static ThemeData dark() {
    final base = FlexThemeData.dark(
      scheme: FlexScheme.blue,
      useMaterial3: true,
      scaffoldBackground: AppTokens.darkWindowBg,
      surface: AppTokens.darkSurface,
      subThemesData: const FlexSubThemesData(
        defaultRadius: AppTokens.radiusMd,
        inputDecoratorRadius: AppTokens.radiusSm,
        cardRadius: AppTokens.radiusLg,
        dialogRadius: AppTokens.radiusXl,
        popupMenuRadius: AppTokens.radiusLg,
        tooltipRadius: AppTokens.radiusSm,
        elevatedButtonRadius: AppTokens.radiusSm,
        outlinedButtonRadius: AppTokens.radiusSm,
        textButtonRadius: AppTokens.radiusSm,
      ),
      visualDensity: VisualDensity.compact,
    );

    return base.copyWith(
      textTheme: GoogleFonts.ibmPlexSansTextTheme(base.textTheme),
      colorScheme: base.colorScheme.copyWith(
        primary: AppTokens.accentDark,
        onPrimary: AppTokens.onAccent,
        primaryContainer: const Color(0xFF12283F),
        onPrimaryContainer: const Color(0xFFB8D6FF),
        surface: AppTokens.darkSurface,
        surfaceContainerHighest: AppTokens.darkSurfaceAlt,
        onSurface: AppTokens.darkTextPrimary,
        onSurfaceVariant: AppTokens.darkTextSecondary,
        outline: AppTokens.darkHairlineStrong,
        outlineVariant: AppTokens.darkHairline,
        error: AppTokens.criticalDark,
      ),
    );
  }
}
