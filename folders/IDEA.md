# Secureapps — The Idea

## What is this?

**Secureapps** is a desktop GUI + CLI tool that scans Flutter/Dart projects for security vulnerabilities, code quality issues, and environment misconfigurations — all in one shot.

Think of it as a **unified security dashboard** for Flutter developers: instead of running Semgrep, checking CVEs in pubspec, auditing the Android manifest, inspecting the host machine, and testing on a device separately, you drop your project in once and get everything back.

---

## The Problem

Building a secure Flutter app today means juggling a dozen tools:

| Task | Tool |
|---|---|
| Find dependency CVEs | `osv.dev`, `dart pub outdated`, manual checking |
| Static analysis | `semgrep`, `dart analyze`, custom scripts |
| APK binary audit | `apktool`, `aapt2`, `MobSF` |
| Live device testing | `adb`, manual install + inspect |
| UI/UX heuristic check | None standard — eyeballs only |
| Host environment audit | `flutter doctor`, manual version checks |
| Network inspection | `mitmproxy`, `Wireshark`, Charles |
| AI-assisted remediation | ChatGPT/Claude tabs, copy-paste context |

There's no single tool that ties all of these together for the Flutter ecosystem. You context-switch between terminals, web dashboards, and proxy tools.

---

## The Idea

**One desktop app that replaces all of the above.**

Secureapps wraps 10 scanners, an AI assistant, a network proxy inspector, and exportable reports into a single Flutter Desktop application. It:

1. **Takes your project** — folder, APK, Git URL, or live device
2. **Runs all applicable scanners in parallel** — dependency CVEs (OSV.dev), static analysis (AST rules + Semgrep), APK binary analysis (Apktool + MobSF), UI/UX heuristics, host environment checks, and live device testing
3. **Shows unified results** — severity-sorted findings with full CVE data, code evidence, file locations, and remediation advice
4. **Lets you deep-dive** — 7-tab inspector (overview, categories, dependencies, widget tree, HTML report, network traffic, AI chat)
5. **AI-assisted remediation** — built-in chat with 6 providers (Gemini, Claude, OpenAI, DeepSeek, MiniMax, GLM), auto-context from findings
6. **Exports** — JSON, SARIF (VS Code), HTML report

---

## What It Does (In Practice)

### Scan
- Drop a **Flutter project folder** → gets SAST + SCA + UI/UX + Host Audit
- Drop an **APK** → gets MAST (Apktool + MobSF) + Project Manifest analysis
- Paste a **Git URL** → clones and scans
- Pick a **live device** → pulls APK via ADB → runs full MAST

### Inspect
- Browse findings by category or severity
- See dependency trees with CVE-affected packages
- Live widget tree via VM Service
- Captured HTTP/HTTPS traffic through built-in proxy
- AI chat with automatic error/context injection

### Report
- One-click export to JSON, VS Code-compatible SARIF, or self-contained HTML

### CLI
- `dart run bin/secureapps.dart` for AI chat without the GUI
- Single-shot query mode

---

## Who Is This For

- **Flutter/Dart developers** shipping to production
- **Security engineers** auditing Flutter codebases
- **CI/CD pipelines** (via CLI + SARIF export)
- **Indie devs and small teams** who want security without the ops overhead

---

## Key Differentiator

> Unified. Flutter-native. Desktop-first.

Most security tools are web dashboards or terminal-only. Secureapps is a **native desktop app** built *in Flutter* for Flutter developers — speaking the same language as the code it scans, running locally, with zero cloud dependency for the core scan.
