# Workspace Memory — OpenCode Subagent Memory Bank

This file maintains persistent memory across agent executions in `testTool` (Secureapps).

---

## 1. Project Context & Stack Memory

- **Architecture**: Local-First Flutter Security & Quality Scanner.
- **Pillars Covered**: 5 Pillars (SAST, SCA, MAST, RASP Audit, DAST Lite).
- **Scanner Registry**: 10 active engines registered in `lib/core/di.dart`.
  - 7 Zero-dependency native engines (`ScaPubspecScanner`, `LicenseCheckScanner`, `DartAnalyzerScanner`, `ProjectManifestScanner`, `PermissionCrossRefScanner`, `HostAuditScanner`, `NetworkSecurityProberScanner`).
  - 3 Conditional external integrations (`SemgrepScanner`, `ApktoolScanner`, `MobsfScanner`).

---

## 2. MCP Integration Specs (`flutter_mcp_kit` & `secureapps_mcp`)

- **Server Endpoint**: `bin/mcp_server.dart` (JSON-RPC 2.0 via stdin/stdout).
- **Available Tools**:
  1. `run_scan`: Executes security scan on target directory or APK.
  2. `list_findings`: Filters detected vulnerabilities by severity or category.
  3. `explain_issue`: Provides threat explanation and CWE/CVE references.
  4. `suggest_fix`: Returns drop-in code fix patches.
  5. `check_dependency`: Queries OSV.dev for package CVEs.
  6. `check_host`: Audits developer environment (Flutter SDK, ADB).

---

## 3. Delegation Log & Milestones

- **2026-08-01**: Configured 5-pillar security platform, PDF Executive Exporter, SARIF GitHub Actions integration, and DAST Lite network prober.
