import 'package:flutter/material.dart';

/// macOS-inspired design tokens layered on top of the existing Secureapps
/// palette. Values are tuned for the Linear/Stripe-style "quiet chrome"
/// direction required by the report (§6) while staying consistent with
/// macOS Big Sur / Sonoma visual language.
class MacosTokens {
  // ── Window chrome ───────────────────────────────────────────────────────
  static const titleBarHeight = 52.0;
  static const sidebarWidth = 248.0;
  static const sidebarWidthCompact = 220.0;
  static const sidebarHeaderHeight = 64.0;
  static const contentMaxWidth = 980.0; // reading column for detail panel

  // ── Radii (macOS uses larger, softer corners than Material) ────────────
  static const radiusXs = 4.0;
  static const radiusSm = 6.0;
  static const radiusMd = 8.0;   // controls, chips
  static const radiusLg = 12.0;  // cards
  static const radiusXl = 16.0;  // surfaces
  static const radiusFull = 999.0;

  // ── Vibrancy surfaces (translucent layers) ────────────────────────────
  // Dark
  static const darkWindowBg = Color(0xFF1C1C1E);      // NSWindow background
  static const darkSidebarBg = Color(0xFF1C1C1E);     // sidebar opaque
  static const darkSidebarVibrant = Color(0x661C1C1E); // over-blur tint
  static const darkSurface = Color(0xFF2C2C2E);       // raised surface
  static const darkSurfaceAlt = Color(0xFF242426);   // recessed surface
  static const darkContentBg = Color(0xFF1F1F22);
  static const darkHairline = Color(0x1FFFFFFF);      // 12% white hairline
  static const darkHairlineStrong = Color(0x33FFFFFF);// 20% white

  // Light
  static const lightWindowBg = Color(0xFFECECEC);
  static const lightSidebarBg = Color(0xFFE6E6E6);
  static const lightSurface = Color(0xFFF7F7F7);
  static const lightSurfaceAlt = Color(0xFFEFEFEF);
  static const lightContentBg = Color(0xFFFBFBFB);
  static const lightHairline = Color(0x1E000000);
  static const lightHairlineStrong = Color(0x33000000);

  // ── Text ──────────────────────────────────────────────────────────────
  static const darkTextPrimary = Color(0xFFF5F5F7);
  static const darkTextSecondary = Color(0xFFAEAEB2);
  static const darkTextTertiary = Color(0xFF8E8E93);

  static const lightTextPrimary = Color(0xFF1D1D1F);
  static const lightTextSecondary = Color(0xFF6E6E73);
  static const lightTextTertiary = Color(0xFF8E8E93);

  // ── Accents (state-only colors per report §6) ─────────────────────────
  static const accent = Color(0xFF007AFF);   // system blue
  static const accentPurple = Color(0xFF8B5CF6);
  static const accentTeal = Color(0xFF06B6D4);

  // Severity (re-mapped to macOS system red/orange/yellow)
  static const critical = Color(0xFFFF3B30);  // system red
  static const high = Color(0xFFFF9500);      // system orange
  static const medium = Color(0xFFFFCC00);    // system yellow
  static const low = Color(0xFF34C759);      // system green (info-ish)
  static const info = Color(0xFF8E8E93);     // system gray

  // Severity surfaces (for chip backgrounds)
  static const criticalSurface = Color(0x1AFF3B30);
  static const highSurface = Color(0x1AFF9500);
  static const mediumSurface = Color(0x1AFFCC00);
  static const lowSurface = Color(0x1A34C759);
  static const infoSurface = Color(0x1A8E8E93);

  // ── Spacing scale (preserved from existing tokens) ────────────────────
  static const space1 = 4.0;
  static const space2 = 8.0;
  static const space3 = 12.0;
  static const space4 = 16.0;
  static const space6 = 24.0;
  static const space8 = 32.0;
  static const space12 = 48.0;
  static const space16 = 64.0;

  // ── Elevation ─────────────────────────────────────────────────────────
  // macOS uses very subtle shadows. We keep one soft elevation for cards.
  static List<BoxShadow> cardShadow(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return [
      BoxShadow(
        color: dark
            ? Colors.black.withValues(alpha: 0.30)
            : Colors.black.withValues(alpha: 0.04),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ];
  }
}

/// Helper to resolve theme-aware hairlines (sidebar separators, card borders).
class MacosHairline {
  static Color of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkHairline
          : MacosTokens.lightHairline;

  static Color strong(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkHairlineStrong
          : MacosTokens.lightHairlineStrong;
}

/// Helper to resolve theme-aware sidebar background.
class MacosSidebarBg {
  static Color of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkSidebarBg
          : MacosTokens.lightSidebarBg;
}

/// Helper to resolve theme-aware window content background.
class MacosContentBg {
  static Color of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkContentBg
          : MacosTokens.lightContentBg;

  static Color surface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkSurface
          : MacosTokens.lightSurface;

  static Color surfaceAlt(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkSurfaceAlt
          : MacosTokens.lightSurfaceAlt;
}

/// Helper to resolve theme-aware text colors.
class MacosText {
  static Color primary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkTextPrimary
          : MacosTokens.lightTextPrimary;

  static Color secondary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkTextSecondary
          : MacosTokens.lightTextSecondary;

  static Color tertiary(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? MacosTokens.darkTextTertiary
          : MacosTokens.lightTextTertiary;
}