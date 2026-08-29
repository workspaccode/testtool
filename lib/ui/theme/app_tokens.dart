import 'package:flutter/material.dart';

import '../../domain/models/finding_tag.dart';
import '../../domain/models/severity.dart';

/// Security-ops design system — single source of truth for colors, radii,
/// spacing, and chrome metrics. Dark-first (GitHub-dark family), with light
/// variants tuned to the same hierarchy.
///
/// Theme-aware access goes through [AppColors] / [AppShadows]; raw values
/// live on [AppTokens] for places where a `const` is required.
class AppTokens {
  // ── Window chrome (dense, desktop-first) ─────────────────────────────────
  static const titleBarHeight = 44.0;
  static const tabBarHeight = 36.0;
  static const sidebarWidth = 240.0;
  static const sidebarWidthCompact = 216.0;
  static const contentMaxWidth = 980.0;
  static const listPaneWidth = 380.0;

  // ── Radii ────────────────────────────────────────────────────────────────
  static const radiusXs = 3.0; // micro chips
  static const radiusSm = 4.0; // inputs, small chips
  static const radiusMd = 6.0; // controls, default
  static const radiusLg = 8.0; // cards, code blocks
  static const radiusXl = 12.0; // dialogs, large surfaces
  static const radiusFull = 999.0;

  // ── Spacing (8-point grid + the dense 2) ─────────────────────────────────
  static const space0 = 2.0;
  static const space1 = 4.0;
  static const space2 = 8.0;
  static const space3 = 12.0;
  static const space4 = 16.0;
  static const space6 = 24.0;
  static const space8 = 32.0;
  static const space12 = 48.0;

  // ── Surfaces — dark (GitHub-dark family) ────────────────────────────────
  static const darkWindowBg = Color(0xFF0D1117); // canvas: window, sidebar
  static const darkSurface = Color(0xFF161B22); // cards, list rows, panels
  static const darkSurfaceAlt = Color(0xFF1C2128); // inset wells, hovered rows
  static const darkElevated = Color(0xFF22272E); // menus, tooltips, popups
  static const darkHairline = Color(0x1FFFFFFF); // 12% white
  static const darkHairlineStrong = Color(0x33FFFFFF); // 20% white

  // ── Surfaces — light ────────────────────────────────────────────────────
  static const lightWindowBg = Color(0xFFF6F8FA);
  static const lightSidebarBg = Color(0xFFEEF1F4);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceAlt = Color(0xFFF0F3F6);
  static const lightElevated = Color(0xFFFFFFFF);
  static const lightHairline = Color(0x1F000000);
  static const lightHairlineStrong = Color(0x33000000);

  // ── Text ────────────────────────────────────────────────────────────────
  static const darkTextPrimary = Color(0xFFE6EDF3);
  static const darkTextSecondary = Color(0xFF8B949E);
  static const darkTextTertiary = Color(0xFF6E7681);

  static const lightTextPrimary = Color(0xFF1F2328);
  static const lightTextSecondary = Color(0xFF57606A);
  static const lightTextTertiary = Color(0xFF8C959F);

  // ── Accent (brightness pair) ────────────────────────────────────────────
  static const accentDark = Color(0xFF58A6FF);
  static const accentLight = Color(0xFF007AFF);
  static const onAccent = Color(0xFFFFFFFF);

  static const successDark = Color(0xFF3FB950);
  static const successLight = Color(0xFF1A7F37);

  // ── Severity palette (dark / light pairs) ───────────────────────────────
  static const criticalDark = Color(0xFFF85149);
  static const criticalLight = Color(0xFFCF222E);
  static const highDark = Color(0xFFF0883E);
  static const highLight = Color(0xFFBC4C00);
  static const mediumDark = Color(0xFFE3B341);
  static const mediumLight = Color(0xFF9A6700);
  static const lowDark = Color(0xFF3FB950);
  static const lowLight = Color(0xFF1A7F37);
  static const infoDark = Color(0xFF8B949E);
  static const infoLight = Color(0xFF57606A);

  // ── Code / terminal palette ─────────────────────────────────────────────
  static const darkCodeBg = Color(0xFF0D1117);
  static const darkCodeText = Color(0xFFC9D1D9);
  static const lightCodeBg = Color(0xFFF6F8FA);
  static const lightCodeText = Color(0xFF24292F);

  // Severity chip opacity treatment.
  static const severitySurfaceAlpha = 0.15;
  static const severityBorderAlpha = 0.35;
}

/// Theme-aware color resolvers. Use these everywhere instead of reading
/// [AppTokens] brightness pairs by hand.
class AppColors {
  static bool _dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color window(BuildContext c) =>
      _dark(c) ? AppTokens.darkWindowBg : AppTokens.lightWindowBg;

  static Color sidebar(BuildContext c) =>
      _dark(c) ? AppTokens.darkWindowBg : AppTokens.lightSidebarBg;

  static Color surface(BuildContext c) =>
      _dark(c) ? AppTokens.darkSurface : AppTokens.lightSurface;

  static Color surfaceAlt(BuildContext c) =>
      _dark(c) ? AppTokens.darkSurfaceAlt : AppTokens.lightSurfaceAlt;

  static Color elevated(BuildContext c) =>
      _dark(c) ? AppTokens.darkElevated : AppTokens.lightElevated;

  static Color hairline(BuildContext c) =>
      _dark(c) ? AppTokens.darkHairline : AppTokens.lightHairline;

  static Color hairlineStrong(BuildContext c) =>
      _dark(c) ? AppTokens.darkHairlineStrong : AppTokens.lightHairlineStrong;

  static Color textPrimary(BuildContext c) =>
      _dark(c) ? AppTokens.darkTextPrimary : AppTokens.lightTextPrimary;

  static Color textSecondary(BuildContext c) =>
      _dark(c) ? AppTokens.darkTextSecondary : AppTokens.lightTextSecondary;

  static Color textTertiary(BuildContext c) =>
      _dark(c) ? AppTokens.darkTextTertiary : AppTokens.lightTextTertiary;

  static Color accent(BuildContext c) =>
      _dark(c) ? AppTokens.accentDark : AppTokens.accentLight;

  static Color onAccent(BuildContext c) => AppTokens.onAccent;

  static Color success(BuildContext c) =>
      _dark(c) ? AppTokens.successDark : AppTokens.successLight;

  static Color codeBg(BuildContext c) =>
      _dark(c) ? AppTokens.darkCodeBg : AppTokens.lightCodeBg;

  static Color codeText(BuildContext c) =>
      _dark(c) ? AppTokens.darkCodeText : AppTokens.lightCodeText;

  /// The single severity palette resolver (dark/light pairs).
  static Color severity(BuildContext c, Severity severity) {
    switch (severity) {
      case Severity.critical:
        return _dark(c) ? AppTokens.criticalDark : AppTokens.criticalLight;
      case Severity.high:
        return _dark(c) ? AppTokens.highDark : AppTokens.highLight;
      case Severity.medium:
        return _dark(c) ? AppTokens.mediumDark : AppTokens.mediumLight;
      case Severity.low:
        return _dark(c) ? AppTokens.lowDark : AppTokens.lowLight;
      case Severity.info:
        return _dark(c) ? AppTokens.infoDark : AppTokens.infoLight;
    }
  }

  /// Tinted chip/badge surface for a severity.
  static Color severitySurface(BuildContext c, Severity s) =>
      severity(c, s).withValues(alpha: AppTokens.severitySurfaceAlpha);

  /// Border tone for a severity chip/badge.
  static Color severityBorder(BuildContext c, Severity s) =>
      severity(c, s).withValues(alpha: AppTokens.severityBorderAlpha);

  /// Categorical (finding-tag) color. Mid-tone palette reads on both modes.
  static Color tag(BuildContext c, FindingTag tag) =>
      Color(tag.colorValue).withValues(alpha: 1.0);

  /// Severity-derived color for a domain, used where a domain needs a tone.
  static Color domainSeverity(BuildContext c, FindingDomain domain) {
    switch (domain) {
      case FindingDomain.security:
        return severity(c, Severity.critical);
      case FindingDomain.license:
        return severity(c, Severity.medium);
      case FindingDomain.quality:
        return severity(c, Severity.info);
      case FindingDomain.runtime:
        return severity(c, Severity.high);
    }
  }

  /// Score → severity mapping shared by score cards and summaries.
  static Severity scoreSeverity(num score) {
    if (score >= 80) return Severity.low;
    if (score >= 50) return Severity.medium;
    return Severity.critical;
  }
}

/// Theme-aware shadow recipes. Dark mode uses heavier black shadows (they read
/// as elevation on charcoal); light mode stays whisper-soft.
class AppShadows {
  static bool _dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static List<BoxShadow> card(BuildContext context) {
    return [
      BoxShadow(
        color: _dark(context)
            ? Colors.black.withValues(alpha: 0.35)
            : Colors.black.withValues(alpha: 0.05),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ];
  }

  static List<BoxShadow> popup(BuildContext context) {
    return [
      BoxShadow(
        color: _dark(context)
            ? Colors.black.withValues(alpha: 0.50)
            : Colors.black.withValues(alpha: 0.12),
        blurRadius: 24,
        offset: const Offset(0, 8),
      ),
    ];
  }
}
