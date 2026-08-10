# Secureapps — Deep Think

> AI-powered security scanner and development assistant for Flutter/Dart projects.
> Renamed from `vibeyard` → `secureapps`.

---

## Vision

Scan **your project** AND **your machine** in one shot. Get dependency CVEs, static analysis,
host environment audit, UI/UX heuristics, APK binary analysis, live device testing,
network traffic inspection, and an AI assistant — all in a desktop GUI + CLI.

---

## Architecture Overview

```
┌──────────────────────────────────────────────────────────┐
│                     Flutter Desktop (GUI)                 │
│  ┌─────────┐ ┌──────────┐ ┌──────────┐ ┌─────────────┐  │
│  │  Home   │→│ Progress │→│ Results  │→│  Inspector   │  │
│  │ Screen  │ │  Screen  │ │  Screen  │ │  (7 Tabs)   │  │
│  └─────────┘ └──────────┘ └──────────┘ └─────────────┘  │
│                                      ↕                   │
│  ┌──────────────────────────────────────────────────┐    │
│  │             State (Riverpod Providers)            │    │
│  │  scanProvider · aiProviders · proxyProviders     │    │
│  └──────────────────────────────────────────────────┘    │
│                                      ↕                   │
│  ┌──────────────────────────────────────────────────┐    │
│  │               ScanOrchestrator                    │    │
│  │  runs 10 scanners in parallel via Future.wait    │    │
│  └──────────────────────────────────────────────────┘    │
│              ↕            ↕            ↕                  │
│  ┌──────────┐ ┌─────────┐ ┌─────────────────────┐        │
│  │  SAST    │ │  SCA    │ │  Host Audit         │        │
│  │  28 rules│ │  OSV.dev│ │  Flutter/Dart/ADB/Env│        │
│  ├──────────┤ ├─────────┤ ├─────────────────────┤        │
│  │  MAST    │ │  UI/UX  │ │  Live Device        │        │
│  │  APK/    │ │  5 rules│ │  ADB + MobSF        │        │
│  │  MobSF   │ │         │ │                     │        │
│  └──────────┘ └─────────┘ └─────────────────────┘        │
└──────────────────────────────────────────────────────────┘
                           ↕
┌──────────────────────────────────────────────────────────┐
│               CLI (bin/secureapps.dart)                   │
│  Interactive REPL · 6 AI providers · Project context     │
└──────────────────────────────────────────────────────────┘
```

---

## Entry Points

| File | Role |
|---|---|
| `lib/main.dart` | Bootstrap: logging, window, DI, run app |
| `lib/app.dart` | GoRouter (5 routes), locale + theme state, MaterialApp.router |
| `bin/secureapps.dart` | CLI: interactive REPL or single-shot query |

---

## Routes (GoRouter)

| Route | Screen | Purpose |
|---|---|---|
| `/` | HomeScreen | Drag-drop zone, 4 target pickers |
| `/scanning` | ScanProgressScreen | Live progress bars per scanner |
| `/results` | ResultsScreen | Finding list + filters + detail panel |
| `/inspector` | InspectorScreen | 7-tab deep inspection |
| `/settings` | SettingsScreen | Tool versions, env inspector, cache |

---

## Every Screen in Detail

### 1. HomeScreen (`/`)
- **File:** `lib/ui/screens/home/home_screen.dart`
- Drag-and-drop zone for project folder or APK
- 4 target picker cards:
  - **Folder** — picks a source directory via `file_picker`
  - **APK** — picks an `.apk` file
  - **Git URL** — text field for `git clone` URL + branch
  - **Live Device** — opens `DevicePickerDialog` (ADB device list + package name)
- Sets `activeTargetProvider`, triggers navigation to `/scanning`
- Shows recent scan history (from `latestResultProvider`)
- Settings button → `/settings`

### 2. ScanProgressScreen (`/scanning`)
- **File:** `lib/ui/screens/scan_progress/scan_progress_screen.dart`
- Listens to `progressStreamProvider` (broadcast from `ProgressBus`)
- Per-scanner progress bars with phase labels
- Live log lines (`ScanLog`) per scanner
- Handles `ScannerUnavailable` events → shows install instructions dialog
- Handles `ScanFailed` → shows error
- Auto-navigates to `/results` on completion
- Cancel button stops the orchestrator

### 3. ResultsScreen (`/results`)
- **File:** `lib/ui/screens/results/results_screen.dart`
- **Filter bar:** severity chips (critical/high/medium/low/info) + FindingTag pills
- **Search bar:** filter by title, ruleId, package name, or file path
- **Layout:** split panel — left list (480px), right detail (CveDetailPanel)
- **Group toggle:** flat list vs grouped by FindingTag
- **Export:** JSON, SARIF (VS Code), HTML
- **Findings** sorted by severity score descending

#### CveDetailPanel
- **File:** `lib/ui/screens/results/widgets/cve_detail_panel.dart`
- Shows: severity chip, CVSS score, ruleId badge, title, description
- Package info box (affected package, version, fix version)
- Location box (file path + line numbers)
- Evidence code snippet (monospace)
- Remediation with green fix icon
- CWE + References (clickable URLs)
- **Copy button** — formats finding to clipboard text
- **Ask AI button** — sends finding to AI context, opens AI tab

### 4. InspectorScreen (`/inspector`)
- **File:** `lib/ui/screens/inspector/inspector_shell.dart`
- 7 tabs with `TabController`:

| # | Tab | Widget | File |
|---|---|---|---|
| 1 | **Overview** | Stat cards + metadata + scanner outcomes | `overview_tab.dart` |
| 2 | **By Category** | Findings grouped by FindingTag with filters | `category_tab.dart` |
| 3 | **Dependencies** | SCA CVEs by package + Host Audit section | `dependency_graph_tab.dart` |
| 4 | **Widget Tree** | VM Service live widget inspector | `widget_tree_tab.dart` |
| 5 | **HTML Report** | Embedded WebView of exported HTML | `webview_report_tab.dart` |
| 6 | **Network** | HTTP proxy + traffic capture | `network_tab.dart` |
| 7 | **AI** | Multi-provider chat assistant | `ai_chat_tab.dart` |

#### Tab 1 — Overview
- Stat cards: total findings, critical/high/medium/low counts
- Scan metadata: run ID, target path, start/end time, duration
- Scanner outcomes table (name, status, findings count, duration)

#### Tab 2 — By Category
- TagPill filters at top
- Findings grouped by FindingTag
- Each group shows ruleId, title, severity, file location

#### Tab 3 — Dependencies
- **Section 1: Dependency Tree** — SCA findings grouped by package name
  - Expandable package cards with version badge
  - Per-CVE rows showing CVE ID, CVSS, title, fix version
  - Green checkmark when all dependencies are clean
- **Section 2: Host Machine Audit** — host findings with rich cards
  - Per-rule icons (Flutter, Dart, ADB, Key, etc.)
  - Rule ID badge, severity, title, description, remediation
  - Green checkmark when host environment is clean

#### Tab 4 — Widget Tree
- Connects to VM Service via `vm_service` package
- Isolate selector dropdown
- Live widget tree browser (expandable nodes)
- Selected widget properties panel

#### Tab 5 — HTML Report
- `WebView` widget showing the exported HTML report
- Generated by `HtmlExporter` on-the-fly

#### Tab 6 — Network
- **Control bar:** start/stop proxy (127.0.0.1:8888), clear traffic, port field
- **Traffic list:** scrollable list of HTTP requests with method badge (GET/POST/etc.), status code badge, host, path, duration
- **Traffic detail:** Request tab (method, URL, headers, body) + Response tab (status, headers, body)

#### Tab 7 — AI Chat
- **Message list:** scrollable chat bubbles (user + assistant)
- **Input bar:** text field + send button
- **Settings drawer:** provider selector (Gemini/Claude/OpenAI/DeepSeek/MiniMax/GLM), API key field, model dropdown, base URL
- **Error context panel:** auto-captured errors + manual paste + file context
- Streams AI responses token-by-token

### 5. SettingsScreen (`/settings`)
- **File:** `lib/ui/screens/settings/settings_screen.dart`
- Tool version checks: semgrep, adb, aapt2, apktool, docker, git
  - Shows installed version or "not found" in red
- Environment inspector: lists PATH, ANDROID_HOME, JAVA_HOME, etc.
- OSV cache stats (entries count, TTL)
- Update check via GitHub Releases
- App paths info (data, cache, temp, bin dirs)

---

## Scanners (10 Total)

### 1. SCA — pubspec dependencies (`sca_pubspec`)
- **Category:** sca | **File:** `lib/scanners/sca_pubspec/sca_pubspec_scanner.dart`
- Parses `pubspec.lock` → queries OSV.dev API (batch) → CVE findings
- Uses `OsvClient` with Hive-backed 24h TTL cache

### 2. SAST — Dart Analyzer (`sast_dart_analyzer`)
- **Category:** sast | **File:** `lib/scanners/sast_dart_analyzer/dart_analyzer_scanner.dart`
- Globs all `.dart` files → parses with `analyzer` package AST
- Runs **28 rules** across 8 categories:

| Category | Rules |
|---|---|
| **Security** | HardcodedSecrets, InsecureHttp, WebViewJavaScript, InsecureRandom, UnsafeDeeplink, InsecureStorage, BackendUrlSecurity |
| **Crypto** | WeakCrypto |
| **Network** | MissingCertPinning, TrustAllCerts |
| **Bluetooth** | BluetoothSecurity |
| **WiFi** | WifiSecurity |
| **Injection** | SqlInjection, CommandInjection, PathTraversal |
| **State Mgmt** | StateManagementMisuse, BlocEmit, BlocClose, BlocBuilderMissingBloc, BlocEmptyListener, BlocConsumerGuard, PreferConsumerWidget, PreferContextSelect |
| **Performance** | MissingConst, WidgetDuplication, CrossFileWidgetDuplication, PreferListViewSeparated |

### 3. SAST — Semgrep (`sast_semgrep`)
- **Category:** sast | **File:** `lib/scanners/sast_semgrep/semgrep_scanner.dart`
- Shells out to `semgrep` with `p/dart` + `p/secrets` configs
- Parses JSON results → vulnerability findings

### 4. MAST — Apktool (`mast_apktool`)
- **Category:** mast | **File:** `lib/scanners/mast_apktool/apktool_scanner.dart`
- Decodes AndroidManifest.xml via aapt2/aapt/apktool fallback chain
- Runs **10+ ManifestRules**:
  - `VBY-AND-001` Debig​gable enabled (high)
  - `VBY-AND-002` allowBackup (medium)
  - `VBY-AND-003` usesCleartextTraffic (medium)
  - `VBY-AND-004` Exported activity (high)
  - `VBY-AND-005` No networkSecurityConfig (low)
  - `VBY-AND-006` Exported provider (high)
  - `VBY-AND-007` Custom taskAffinity (low)
  - `VBY-AND-009` Normal protectionLevel (info)
  - `VBY-AND-010` Dangerous permissions (medium)
  - Plus: backup rules, clipboard, JS bridge, crypto providers, logging, data extraction

### 5. MAST — MobSF (`mast_mobsf`)
- **Category:** mast | **File:** `lib/scanners/mast_mobsf/mobsf_scanner.dart`
- REST API client for Mobile Security Framework (Docker)
- Uploads APK → polls for completion → maps JSON to findings

### 6. Live Device (`live_device`)
- **Category:** runtime | **File:** `lib/scanners/live_device/live_device_scanner.dart`
- Pulls APK from connected Android device via ADB
- Runs ApktoolScanner + MobsfScanner on the pulled APK

### 7. UI/UX (`uiux`)
- **Category:** uiux | **File:** `lib/scanners/uiux/uiux_scanner.dart`
- Runs 5 heuristic rules on source `.dart` files:
  - **TapTargetSize** — touch targets < 48x48 logical pixels
  - **MissingSemantics** — GestureDetector/InkWell without semantics labels
  - **RtlSafety** — hardcoded left/right alignment
  - **ColorContrast** — foreground/background contrast ratio < 3:1
  - **OverflowDetector** — non-Flex overflow in Column/Row

### 8. Project Manifest (`project_manifest`)
- **Category:** mast | **File:** `lib/scanners/project_manifest/project_manifest_scanner.dart`
- Reads AndroidManifest from source directory (no APK needed)
- Runs the same ManifestRules as ApktoolScanner

### 9. Host Audit (`host_audit`)
- **Category:** host | **File:** `lib/scanners/host_audit/host_audit_scanner.dart`
- Runs 4 checks from a single `flutter --version --machine` call + env scan:
  - **HOST-FL-001** (high) — Flutter SDK outdated
  - **HOST-DART-001** (medium) — Dart SDK outdated
  - **HOST-FL-002** (low) — Non-stable Flutter channel
  - **HOST-ADB-001** (medium) — ADB over WiFi active
  - **HOST-ENV-001** (info) — Sensitive env var names detected
- All `Process.run` calls wrapped in `_safeRun()` (catches `ProcessException`)

### 10. Registry (`registry.dart`)
- Factory-based lazy instantiation
- `instantiate()` creates all 10 scanners
- `orchestrator` filters by `canHandle(target)` before running

---

## Orchestrator (Scan Engine)

**File:** `lib/orchestrator/scan_orchestrator.dart`

```
run(target):
  1. Generate runId from timestamp
  2. registry.instantiate() → 10 scanners
  3. Filter by canHandle(target)
  4. For each scanner (parallel via Future.wait):
     a. checkAvailability() — skip if unavailable
     b. Iterate scanner.scan(ctx) stream
     c. Route events:
        - ScanFinding → add to findings list
        - ScanCompleted → record ScannerOutcome
        - ScanFailed → log + record failure
  5. Build ScanResult with all findings + outcomes + severity counts
  6. Store in latestResultProvider
```

**ProgressBus** (`lib/orchestrator/progress_bus.dart`):
- Broadcast `StreamController<ScannerProgressEvent>`
- Each event has `scannerName` + `ScanEvent` subtype
- UI listens via `progressStreamProvider`

---

## AI Assistant

### Architecture — 6 Providers, 1 Interface

```
AiProvider (abstract)
├── GeminiProvider      → generativelanguage.googleapis.com (SSE)
├── ClaudeProvider      → anthropic.com (SSE, x-api-key)
├── OpenAIProvider      → api.openai.com (SSE, standard chat/completions)
│   └── .deepSeek()     → api.deepseek.com (same class, different base URL)
├── MiniMaxProvider     → api.minimax.chat (OpenAI-compatible)
└── GlmProvider         → open.bigmodel.cn (OpenAI-compatible)
```

### AiService (`lib/services/ai/ai_service.dart`)
- Manages provider instances, config persistence (Hive JSON), chat histories
- `streamMessage()` — async generator, streams tokens, saves to history
- `sendMessage()` — single response, saves to history
- `readFileContext()` — reads project files for AI context
- `captureError()` — stores last runtime error for context

### In-App Chat Panel
- **AiChatTab** — 7th inspector tab
- **ChatSettingsDrawer** — provider/model/key config with persistence
- **MessageBubble** — user/assistant message rendering
- **ErrorContextPanel** — auto-captured errors + manual paste + file context
- **Ask AI button** on CveDetailPanel — sends finding to AI context

### CLI Agent (`bin/secureapps.dart` + `lib/cli/`)
- Interactive REPL with `/clear`, `/config`, `/providers`, `/context`, `/exit`
- Single-shot mode: `dart run bin/secureapps.dart "query"`
- Config via env vars (`SECUREAPPS_API_KEY`, `SECUREAPPS_PROVIDER`, `SECUREAPPS_MODEL`) or `.secureapps_config.json`
- Project context auto-gathered (pubspec, deps, source files, git log, test count)

---

## Network Proxy Inspector

**Files:** `lib/services/proxy/`

- **Pure Dart HTTP proxy** — `ServerSocket` at `127.0.0.1:8888`
  - HTTP forward: reads request, forwards to target, streams response back
  - HTTPS CONNECT: establishes tunnel, relays raw bytes bidirectionally
- **TrafficRecord** — captures method, URL, status, request/response headers + body, duration
- **SystemProxyConfig** — sets/clears OS proxy:
  - Windows: registry (`ProxyEnable` + `ProxyServer`)
  - macOS: `networksetup -setwebproxy`
  - Linux: `gsettings` (GNOME)
- **UI:** control bar (start/stop/clear/port) + traffic list (method/status/host/duration badges) + detail (request/response tabs)

---

## State Management (Riverpod)

| Provider Domain | File | Providers |
|---|---|---|
| Scan | `scan_providers.dart` | `progressBusProvider`, `orchestratorProvider`, `activeTargetProvider`, `progressStreamProvider`, `scanRunnerProvider`, `latestResultProvider` |
| AI | `ai_providers.dart` | `aiServiceProvider`, `aiProvidersConfigProvider`, `activeAiProviderConfigProvider`, `activeAiProviderProvider`, `aiChatHistoryProvider`, `errorContextProvider`, `projectContextProvider` |
| Proxy | `proxy_providers.dart` | `proxyServiceProvider`, `systemProxyConfigProvider`, `proxyStateProvider`, `proxyRecordsProvider`, `proxyActiveProvider`, `proxyPortProvider` |

---

## Data Sources

| Source | File | What it does |
|---|---|---|
| **OSV.dev** | `osv_client.dart` | Batch CVE query with retry + Hive cache (24h) |
| **OSV Cache** | `osv_cache.dart` | Hive-backed TTL cache |
| **OSV Models** | `osv_models.dart` | `OsvQuery`, `OsvVulnerability`, `OsvSeverity`, `OsvAffectedRange` |
| **ADB** | `adb_client.dart` | Device list, package list, APK pull/install |
| **APK Inspector** | `apk_inspector.dart` | ZIP reader: manifest, permissions, ABIs, signatures, DEX count |

---

## Report Exporters

| Format | File | Output |
|---|---|---|
| **JSON** | `json_exporter.dart` | Full structured JSON of `ScanResult` |
| **SARIF** | `sarif_exporter.dart` | SARIF 2.1.0 (VS Code compatible) |
| **HTML** | `html_exporter.dart` | Static HTML page with summary grid + outcomes + findings |

---

## Domain Model Map

```
Vulnerability
├── id (unique)
├── ruleId (e.g. "HOST-FL-001", "VBY-SEC-001", "CVE-2024-XXXX")
├── severity (critical/high/medium/low/info)
├── category (sca/sast/mast/uiux/runtime/host)
├── scannerName (e.g. "host_audit", "sast_dart_analyzer")
├── title, description, remediation
├── location (filePath + line/col)
├── evidence (code snippet)
├── cveId, cweId, cvssScore
├── affectedPackage, affectedVersion, fixedVersion
└── detectedAt

ScanResult
├── runId, target, startedAt, finishedAt
├── outcomes (per-scanner status + duration)
├── findings (List<Vulnerability>)
└── counts (SeverityCounts)
```

---

## Theme & Localization

- **Theme:** FlexColorScheme (deepPurple seed, Material 3)
  - Light + Dark via `SecureappsTheme.light()` / `SecureappsTheme.dark()`
  - Tokens in `lib/ui/theme/tokens.dart`
- **Localization:** 3 files (base + en + ar), 5 screen strings
  - Arabic supported (Egyptian dialect)
- **Window:** 1280x800, centered, desktop-only via `window_manager`

---

## CLI Tool Reference

```
dart run bin/secureapps.dart          → interactive chat
dart run bin/secureapps.dart <query>  → single answer
dart run bin/secureapps.dart --help   → help text

Interactive commands:
  /help        Show help
  /clear       Clear chat history
  /config      Show current AI provider config
  /providers   List available providers with status
  /context     Show current project context
  /exit        Quit

Environment variables:
  SECUREAPPS_API_KEY    API key for AI provider
  SECUREAPPS_PROVIDER   Provider type (gemini, claude, openai, etc.)
  SECUREAPPS_MODEL      Model name override
```

---

## DI Registration (GetIt)

**File:** `lib/core/di.dart`

```dart
// Singletons
AppPaths, OsvCache, OsvClient, AiService,
SubprocessRunner, AdbClient, ScannerRegistry,
ProgressBus, ScanOrchestrator

// ScannerRegistry (10 factories)
ScaPubsubspecScanner, DartAnalyzerScanner, SemgrepScanner,
ApktoolScanner, MobsfScanner, LiveDeviceScanner,
UiUxScanner, ProjectManifestScanner, HostAuditScanner
```

---

## Key Design Decisions

| Decision | Rationale |
|---|---|
| **Pure Dart HTTP proxy** (no mitmproxy) | Zero external deps, simpler distribution |
| **Raw `ServerSocket`** over `HttpServer` + shelf | Full control over CONNECT tunneling |
| **Batch OSV query** instead of per-vuln fetches | Eliminates N+1 HTTP requests |
| **Factory-based scanner registry** | Lazy instantiation, clean DI |
| **Hive for AI config** | Persist API keys across sessions |
| **File-based `.secureapps_config.json`** | CLI config without Flutter/Hive deps |
| **Flutter `--machine` JSON** for all SDK info | Avoids separate `dart --version` subprocess |
| **`_safeRun()` wrapper** | Graceful handling when CLI tools not in PATH |

---

## File Count Summary

| Layer | Files |
|---|---|
| Entry Points | 3 |
| Core | 5 |
| Domain Models | 8 |
| Ports | 1 |
| Screens + sub-widgets | 17 |
| Scanners (10) + base + registry | 12 |
| SAST Rules | 28 |
| UI/UX Rules | 5 |
| Manifest Rules | 1 |
| Data Sources | 5 |
| Services (AI, Proxy, Update) | 9 |
| Report Exporters | 3 |
| Orchestrator | 2 |
| State Providers | 3 |
| CLI | 2 |
| Theme/Dialogs/Plugins/L10n | 7 |
| **Total** | **~113 Dart files** |
