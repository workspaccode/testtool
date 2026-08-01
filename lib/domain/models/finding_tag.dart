import 'package:flutter/material.dart';

import 'vulnerability.dart';

/// User-facing category derived from a Vulnerability's ruleId prefix.
enum FindingTag {
  security('Security', 0xFFEF4444, Icons.shield_outlined),
  network('Network', 0xFF06B6D4, Icons.cloud_outlined),
  webview('WebView', 0xFFF97316, Icons.web),
  crypto('Crypto', 0xFFA855F7, Icons.lock_outline),
  storage('Storage', 0xFF14B8A6, Icons.storage),
  bluetooth('Bluetooth', 0xFF3B82F6, Icons.bluetooth),
  wifi('WiFi', 0xFF22C55E, Icons.wifi),
  backend('Backend', 0xFFEC4899, Icons.api),
  android('Android Manifest', 0xFF84CC16, Icons.android),
  signing('Signing', 0xFFEAB308, Icons.verified_user_outlined),
  uiux('UI / UX', 0xFF8B5CF6, Icons.brush_outlined),
  performance('Performance', 0xFFF59E0B, Icons.speed),
  stateMgmt('State Management', 0xFF6366F1, Icons.account_tree_outlined),
  injection('Injection', 0xFFDC2626, Icons.bug_report_outlined),
  dependency('Dependency CVE', 0xFFFB7185, Icons.inventory_2_outlined),
  host('Host Audit', 0xFF00BCD4, Icons.computer_outlined),
  other('Other', 0xFF9CA3AF, Icons.label_outline);

  const FindingTag(this.label, this.colorValue, this.icon);
  final String label;
  final int colorValue;
  final IconData icon;

  Color get color => Color(colorValue);

  static FindingTag fromVulnerability(Vulnerability v) {
    // External scanner tags (MobSF, semgrep) get routed by scanner name first.
    final scanner = v.scannerName;
    if (scanner == 'sca_pubspec') return FindingTag.dependency;
    if (scanner == 'mast_mobsf') return FindingTag.android;
    if (scanner == 'sast_semgrep') return FindingTag.security;

    // Then by ruleId prefix (matches our VBY-* taxonomy).
    final id = v.ruleId;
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
