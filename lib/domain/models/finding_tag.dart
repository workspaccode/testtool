import 'package:flutter/material.dart';

import 'vulnerability.dart';

/// High-level domain bucket for a finding. Drives the first level of
/// separation in the UI: security findings must never be drowned by
/// quality/license noise (see report §5.1).
enum FindingDomain {
  /// Genuine security issues (SAST/MAST/DAST/RASP real vulns).
  security,

  /// License compliance issues (Unknown / Restrictive licenses).
  license,

  /// Code quality & UX issues (tap targets, perf, state mgmt…).
  quality,

  /// Runtime / host audit / dependency CVEs (real CVEs only).
  runtime,
}

/// User-facing category derived from a Vulnerability's ruleId prefix.
enum FindingTag {
  security('Security', 0xFFEF4444, Icons.shield_outlined, FindingDomain.security),
  network('Network', 0xFF06B6D4, Icons.cloud_outlined, FindingDomain.security),
  webview('WebView', 0xFFF97316, Icons.web, FindingDomain.security),
  crypto('Crypto', 0xFFA855F7, Icons.lock_outline, FindingDomain.security),
  storage('Storage', 0xFF14B8A6, Icons.storage, FindingDomain.security),
  bluetooth('Bluetooth', 0xFF3B82F6, Icons.bluetooth, FindingDomain.security),
  wifi('WiFi', 0xFF22C55E, Icons.wifi, FindingDomain.security),
  backend('Backend', 0xFFEC4899, Icons.api, FindingDomain.security),
  android('Android Manifest', 0xFF84CC16, Icons.android, FindingDomain.security),
  signing('Signing', 0xFFEAB308, Icons.verified_user_outlined, FindingDomain.security),
  injection('Injection', 0xFFDC2626, Icons.bug_report_outlined, FindingDomain.security),

  // Real CVE / advisory from OSV.dev (not license noise).
  dependency('Dependency CVE', 0xFFFB7185, Icons.inventory_2_outlined, FindingDomain.runtime),

  // License compliance — separated from CVEs per report §5.1.
  license('License Issue', 0xFFF59E0B, Icons.gavel_outlined, FindingDomain.license),

  // Quality / UX (non-security).
  uiux('UI / UX', 0xFF8B5CF6, Icons.brush_outlined, FindingDomain.quality),
  performance('Performance', 0xFFF59E0B, Icons.speed, FindingDomain.quality),
  stateMgmt('State Management', 0xFF6366F1, Icons.account_tree_outlined, FindingDomain.quality),

  // Host / runtime audit.
  host('Host Audit', 0xFF00BCD4, Icons.computer_outlined, FindingDomain.runtime),

  other('Other', 0xFF9CA3AF, Icons.label_outline, FindingDomain.quality);

  const FindingTag(this.label, this.colorValue, this.icon, this.domain);
  final String label;
  final int colorValue;
  final IconData icon;
  final FindingDomain domain;

  Color get color => Color(colorValue);

  static FindingTag fromVulnerability(Vulnerability v) {
    // License scanner is always a license issue — never a CVE.
    if (v.scannerName == 'sca_license') return FindingTag.license;

    // External scanner tags (MobSF, semgrep) get routed by scanner name first.
    final scanner = v.scannerName;
    if (scanner == 'sca_pubspec') return FindingTag.dependency;
    if (scanner == 'mast_mobsf') return FindingTag.android;
    if (scanner == 'sast_semgrep') return FindingTag.security;

    // Then by ruleId prefix (matches our VBY-* taxonomy).
    final id = v.ruleId;
    if (id.startsWith('VBY-LIC-')) return FindingTag.license;
    if (id.startsWith('CVE-') || id.startsWith('GHSA-')) return FindingTag.dependency;
    if (id.startsWith('VBY-SEC-')) return FindingTag.security;
    if (id.startsWith('VBY-NET-')) return FindingTag.network;
    if (id.startsWith('VBY-WEB-')) return FindingTag.webview;
    if (id.startsWith('VBY-CRYPTO-')) return FindingTag.crypto;
    if (id.startsWith('VBY-STG-')) return FindingTag.storage;
    if (id.startsWith('VBY-BT-')) return FindingTag.bluetooth;
    if (id.startsWith('VBY-WIFI-')) return FindingTag.wifi;
    if (id.startsWith('VBY-BE-')) return FindingTag.backend;
    if (id.startsWith('HOST-')) return FindingTag.host;
    if (id.startsWith('VBY-AND-')) return FindingTag.android;
    if (id.startsWith('VBY-SIG-')) return FindingTag.signing;
    if (id.startsWith('VBY-UIX-')) return FindingTag.uiux;
    if (id.startsWith('VBY-PERF-')) return FindingTag.performance;
    if (id.startsWith('VBY-STATE-')) return FindingTag.stateMgmt;
    if (id.startsWith('VBY-SQL-') ||
        id.startsWith('VBY-CMD-') ||
        id.startsWith('VBY-FS-')) {
      return FindingTag.injection;
    }

    // Fall back by category.
    switch (v.category) {
      case ScanCategory.sca:
        return FindingTag.dependency;
      case ScanCategory.uiux:
        return FindingTag.uiux;
      case ScanCategory.mast:
        return FindingTag.android;
      case ScanCategory.sast:
      case ScanCategory.dast:
      case ScanCategory.runtime:
        return FindingTag.security;
      case ScanCategory.host:
        return FindingTag.host;
    }
  }
}

/// Friendly labels for the four domain buckets — used in the sidebar.
extension FindingDomainX on FindingDomain {
  String get label {
    switch (this) {
      case FindingDomain.security:
        return 'Security';
      case FindingDomain.license:
        return 'License';
      case FindingDomain.quality:
        return 'Quality';
      case FindingDomain.runtime:
        return 'Runtime';
    }
  }

  IconData get icon {
    switch (this) {
      case FindingDomain.security:
        return Icons.shield_outlined;
      case FindingDomain.license:
        return Icons.gavel_outlined;
      case FindingDomain.quality:
        return Icons.auto_awesome_outlined;
      case FindingDomain.runtime:
        return Icons.dns_outlined;
    }
  }

  /// Accent color used for the bucket header in the sidebar.
  Color get accent {
    switch (this) {
      case FindingDomain.security:
        return const Color(0xFFEF4444);
      case FindingDomain.license:
        return const Color(0xFFF59E0B);
      case FindingDomain.quality:
        return const Color(0xFF8B5CF6);
      case FindingDomain.runtime:
        return const Color(0xFF06B6D4);
    }
  }

  /// One-line description shown under the bucket header.
  String get description {
    switch (this) {
      case FindingDomain.security:
        return 'Genuine security issues that block release';
      case FindingDomain.license:
        return 'License compliance — not a vulnerability';
      case FindingDomain.quality:
        return 'Code quality & UX — not a security risk';
      case FindingDomain.runtime:
        return 'Host audit & dependency CVEs';
    }
  }
}