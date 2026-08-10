# Secureapps — Design System
**Version 1.0 · Developer Tools / Security · Flutter Desktop + CLI**

> Security-first. Precision-driven. Built for developers who need to trust what they see.

---

## 01 · Brand Identity

### Positioning
Secureapps sits in the **Developer Tools · Security** category — alongside tools like Cursor, Semgrep, and MobSF. The design language must signal *intelligence*, *precision*, and *authority* without feeling heavy or inaccessible.

### Personality Pillars

| Pillar | Meaning | Anti-pattern |
|---|---|---|
| **Precise** | Every number, badge, and label is exact. No rounding, no vague copy. | Vague language like "some issues found" |
| **Authoritative** | The UI owns its findings with confidence — severity ratings are final. | Hedging: "possible issue", soft colors |
| **Intelligent** | AI suggestions, contextual detail panels, smart grouping feel inevitable. | Dumb lists with no hierarchy or context |
| **Transparent** | Nothing hidden — full CVE IDs, raw evidence, exact file paths. | Summary-only views without drill-down |

### Visual Voice
Dark-first, purple-anchored, code-native. Like a premium terminal that graduated to a GUI.

---

## 02 · Color Palette

### Brand Scale — Purple

| Token | Hex | Usage |
|---|---|---|
| `purple-50` | `#F5F3FF` | Light mode tinted backgrounds |
| `purple-100` | `#EDE9FE` | Hover states (light mode) |
| `purple-200` | `#DDD6FE` | Borders (light mode) |
| `purple-300` | `#C4B5FD` | Muted accents |
| `purple-400` | `#A78BFA` | Primary accent (dark mode) |
| `purple-500` | `#8B5CF6` | Interactive elements |
| `purple-600` | `#7C3AED` | Primary brand |
| `purple-700` | `#6D28D9` | Hover (light mode primary) |
| `purple-800` | `#5B21B6` | Deep accent |
| `purple-900` | `#4C1D95` | Darkest brand surface |
| `purple-950` | `#2E1065` | Near-black purple surface |

**Seed (existing):** `#6750A4` — Material 3 deepPurple. Maps between `purple-600` and `purple-700`.

---

### Neutral Scale — Slate

| Token | Hex | Usage |
|---|---|---|
| `slate-50` | `#F8FAFC` | Light mode page background |
| `slate-100` | `#F1F5F9` | Light mode surface |
| `slate-200` | `#E2E8F0` | Light mode borders |
| `slate-300` | `#CBD5E1` | Disabled text (light) |
| `slate-400` | `#94A3B8` | Muted text |
| `slate-500` | `#64748B` | Secondary text |
| `slate-600` | `#475569` | Body text (light mode) |
| `slate-700` | `#334155` | Dark surface elevated |
| `slate-800` | `#1E293B` | Dark surface base |
| `slate-900` | `#0F172A` | Dark mode page background |
| `slate-950` | `#080D19` | Deepest dark surface |

---

### Semantic Severity Palette
The most important color system in Secureapps. Every severity level has a primary, muted surface, and border token.

| Severity | Label | Primary | Surface (10% opacity) | Border | Dart token |
|---|---|---|---|---|---|
| **Critical** | `CRITICAL` | `#EF4444` | `#EF444419` | `#EF44444D` | `SecureappsTokens.critical` = `0xFFB00020` → update → `0xFFEF4444` |
| **High** | `HIGH` | `#F97316` | `#F9731619` | `#F973164D` | `SecureappsTokens.high` = `0xFFE65100` → update → `0xFFF97316` |
| **Medium** | `MEDIUM` | `#EAB308` | `#EAB30819` | `#EAB3084D` | `SecureappsTokens.medium` = `0xFFF9A825` → update → `0xFFEAB308` |
| **Low** | `LOW` | `#3B82F6` | `#3B82F619` | `#3B82F64D` | `SecureappsTokens.low` = `0xFF1976D2` → update → `0xFF3B82F6` |
| **Info** | `INFO` | `#6B7280` | `#6B728019` | `#6B72804D` | `SecureappsTokens.info` = `0xFF616161` → update → `0xFF6B7280` |

---

### Semantic UI Colors

| Role | Light Mode | Dark Mode | Notes |
|---|---|---|---|
| `background` | `#F8FAFC` | `#0F172A` | Page canvas |
| `surface` | `#FFFFFF` | `#1E293B` | Cards, panels |
| `surface-elevated` | `#F1F5F9` | `#334155` | Drawers, overlays |
| `border` | `#E2E8F0` | `#334155` | All strokes |
| `text-primary` | `#0F172A` | `#F8FAFC` | Headings, labels |
| `text-secondary` | `#475569` | `#94A3B8` | Descriptions, hints |
| `text-muted` | `#94A3B8` | `#64748B` | Timestamps, metadata |
| `accent` | `#7C3AED` | `#A78BFA` | CTAs, focus rings |
| `accent-hover` | `#6D28D9` | `#8B5CF6` | Hover on accent |
| `success` | `#16A34A` | `#4ADE80` | "All clean" states |
| `code-bg` | `#1E293B` | `#0D1117` | Evidence snippets, monospace blocks |
| `code-text` | `#E2E8F0` | `#C9D1D9` | Code inside snippets |

---

## 03 · Typography

### Font Pairing

| Role | Family | Rationale |
|---|---|---|
| **Display / Headings** | `JetBrains Mono` | Code-native, precise, technical — aligns with the developer audience |
| **Body / UI** | `IBM Plex Sans` | Clear, authoritative, humanist — great at small sizes in dense UI |
| **Code / Evidence** | `JetBrains Mono` | Consistent with headings; monospace reinforces raw data feel |

```
Flutter pubspec.yaml:
  google_fonts: ^6.x
  
Usage:
  GoogleFonts.jetBrainsMono(...)  // headings, code, badges
  GoogleFonts.ibmPlexSans(...)    // body, descriptions, labels
```

---

### Type Scale

| Token | Family | Size | Weight | Line Height | Usage |
|---|---|---|---|---|---|
| `display-xl` | JetBrains Mono | 48px | 700 | 1.1 | Scan complete hero number |
| `display-lg` | JetBrains Mono | 36px | 700 | 1.15 | Empty state titles |
| `heading-xl` | JetBrains Mono | 28px | 600 | 1.2 | Screen titles |
| `heading-lg` | JetBrains Mono | 22px | 600 | 1.25 | Tab labels, panel headers |
| `heading-md` | IBM Plex Sans | 18px | 600 | 1.3 | Section headings |
| `heading-sm` | IBM Plex Sans | 15px | 600 | 1.35 | Card titles |
| `body-lg` | IBM Plex Sans | 15px | 400 | 1.6 | Detail panel descriptions |
| `body-md` | IBM Plex Sans | 13px | 400 | 1.55 | List items, metadata |
| `body-sm` | IBM Plex Sans | 12px | 400 | 1.5 | Captions, sub-labels |
| `label-md` | IBM Plex Sans | 13px | 500 | 1.2 | Chip labels, tags |
| `label-sm` | IBM Plex Sans | 11px | 600 | 1.0 | Severity badges (all caps) |
| `code-md` | JetBrains Mono | 13px | 400 | 1.7 | Evidence snippets |
| `code-sm` | JetBrains Mono | 12px | 400 | 1.6 | Inline ruleId references |

**Rule:** Severity badges and ruleId labels are always `label-sm` + `UPPERCASE` + letter-spacing `0.06em`.

---

## 04 · Spacing System

Based on a **4px base unit**. All layout decisions use multiples of 4.

| Token | Value | Usage |
|---|---|---|
| `space-1` | `4px` | Icon-to-label gap, tight internal padding |
| `space-2` | `8px` | Row padding, chip padding |
| `space-3` | `12px` | Card internal padding (compact) |
| `space-4` | `16px` | Card internal padding (standard) |
| `space-6` | `24px` | Section gap, panel padding |
| `space-8` | `32px` | Major section separation |
| `space-12` | `48px` | Screen-level padding, hero spacing |
| `space-16` | `64px` | Full-bleed dividers |

**Dart mapping in `SecureappsTokens`:**
```dart
spaceXs = 4.0   // space-1
spaceSm = 8.0   // space-2
spaceMd = 16.0  // space-4
spaceLg = 24.0  // space-6
spaceXl = 32.0  // space-8
```

**Add to tokens:**
```dart
static const space3 = 12.0;
static const space12 = 48.0;
```

---

## 05 · Border Radius

| Token | Value | Usage |
|---|---|---|
| `radius-xs` | `4px` | Severity badges, inline chips |
| `radius-sm` | `6px` | Small buttons, icon buttons |
| `radius-md` | `10px` | Cards, input fields, dialogs (default) |
| `radius-lg` | `16px` | Large panels, bottom sheets |
| `radius-full` | `999px` | Pill chips (finding tags, filter pills) |

**Rule:** Never mix `radius-lg` and `radius-full` in the same component group. Pick one language per surface type.

---

## 06 · Elevation & Shadow

All shadows use a blue-black tint `rgba(8, 13, 25, ·)` to harmonize with the dark slate palette.

| Level | CSS shadow | Usage |
|---|---|---|
| `elevation-0` | none | Flat rows, table cells |
| `elevation-1` | `0 1px 3px rgba(8,13,25,0.12)` | Default cards |
| `elevation-2` | `0 4px 12px rgba(8,13,25,0.16)` | Hover cards, active panels |
| `elevation-3` | `0 8px 24px rgba(8,13,25,0.22)` | Dialogs, drawers |
| `elevation-4` | `0 16px 48px rgba(8,13,25,0.32)` | Floating overlays, tooltips |

**Dark mode:** Prefer surface-color stepping (surface → surface-elevated) over shadow depth. Shadows are supplementary only.

---

## 07 · Component Patterns

### 7.1 Severity Chip

The most repeated component. Must be instantly scannable.

```
┌──────────────┐
│ ● CRITICAL   │  ← badge pill
└──────────────┘

Anatomy:
- Dot icon (6×6px circle) in severity primary color
- Label: label-sm, UPPERCASE, letter-spacing 0.06em
- Background: severity surface (10% opacity)
- Border: 1px severity border (30% opacity)
- Radius: radius-xs (4px)
- Padding: 2px 8px
```

---

### 7.2 Finding Card (List Row)

```
┌─────────────────────────────────────────────────────┐
│ [HIGH] ●  SQL Injection Risk              [sast]    │
│  lib/data/db_helper.dart : 42             VBY-SEC-007│
└─────────────────────────────────────────────────────┘

Anatomy:
- Left: severity chip (compact, dot-only on narrow widths)
- Title: body-md, weight 500
- Right: category tag (pill) + ruleId (code-sm, muted)
- Bottom row: file path (code-sm, muted) + line number
- Height: 56px (compact), 72px (expanded)
- Hover: elevation-2, border accent (left 3px)
- Selected: surface-elevated bg, left border 3px accent
```

---

### 7.3 Detail Panel Header

```
┌──────────────────────────────────────────────┐
│  [CRITICAL]  [CVE-2024-4823]  CVSS 9.8       │
│                                              │
│  Hardcoded API Secret in Source             │
│  VBY-SEC-001 · sast_dart_analyzer            │
└──────────────────────────────────────────────┘
```

---

### 7.4 Info Box (Package / Location / Evidence)

Reusable container used in `CveDetailPanel` for package info, location, and evidence snippets.

```
┌─────────────────────────────────────────────┐  ← border: 1px border-color
│  [icon]  Section Label            code-sm   │  ← header row, surface-elevated bg
│─────────────────────────────────────────────│
│  content (body-md or code-md)               │  ← body
└─────────────────────────────────────────────┘

- Radius: radius-md
- Header bg: surface-elevated
- Body bg: surface
- Code evidence blocks: code-bg + code-text
```

---

### 7.5 Scanner Outcome Row

Used in Overview tab and ScanProgressScreen.

```
[icon]  sast_dart_analyzer     ██████████  100%   28 findings   1.2s
        ● completed                                  [tag: SAST]
```

---

### 7.6 Stat Card (Overview)

```
┌─────────────────┐
│  47             │  ← display-lg, severity primary color
│  Critical       │  ← body-sm, text-muted
└─────────────────┘

- Width: flex (4 cards equally spaced)
- Border-top: 3px severity primary
- Tap: navigates to filtered findings
```

---

### 7.7 Tag Pill (FindingTag)

```
[sca]  [sast]  [mast]  [host]  [uiux]  [runtime]

- Radius: radius-full
- Padding: 4px 12px
- Selected: accent bg, white text
- Unselected: surface-elevated bg, text-secondary
- Font: label-sm
```

---

### 7.8 Traffic Row (Network Tab)

```
[POST]  api.example.com  /v1/auth/token   200   87ms
```

Method badge color coding:
| Method | Color |
|---|---|
| GET | `#3B82F6` (blue) |
| POST | `#A78BFA` (purple) |
| PUT | `#EAB308` (amber) |
| PATCH | `#F97316` (orange) |
| DELETE | `#EF4444` (red) |
| CONNECT | `#6B7280` (grey) |

Status code badge:
| Range | Color |
|---|---|
| 2xx | `#16A34A` (green) |
| 3xx | `#3B82F6` (blue) |
| 4xx | `#EAB308` (amber) |
| 5xx | `#EF4444` (red) |

---

## 08 · Motion & Animation

**Principle:** Motion communicates state. Never decorative.

| Interaction | Duration | Easing | Pattern |
|---|---|---|---|
| Chip toggle | 150ms | `easeInOut` | Color fade |
| Card hover | 150ms | `easeOut` | Shadow + border elevation |
| Panel slide-in | 250ms | `easeOut` | Slide from right + fade |
| Tab switch | 200ms | `easeInOut` | Cross-fade content |
| Progress bar fill | 300ms | `easeOut` | Linear fill |
| Dialog appear | 200ms | `easeOut` | Scale `0.96→1.0` + fade |
| Toast/snackbar | 250ms in, 200ms out | `easeOut` / `easeIn` | Slide from bottom |
| Scanner row reveal | 100ms stagger | `easeOut` | Fade + slide down 8px |
| AI token stream | — | — | Character append, no animation |

**Rule:** `prefers-reduced-motion` → disable all transforms, use instant color switches.

---

## 09 · Layout Grid

### Desktop Window (1280×800 minimum)

```
┌──────────────────────────────────────────────┐
│  AppBar (56px)                                │
├──────────────────────────────────────────────┤
│  TabBar (48px) — InspectorScreen only        │
├──────────────────────────────────────────────┤
│                                              │
│  Content Area (flex)                         │
│  padding: 24px (spaceLg)                     │
│                                              │
│  ┌──────────────────┐  ┌───────────────────┐ │
│  │  List panel      │  │  Detail panel     │ │
│  │  480px fixed     │  │  flex             │ │
│  └──────────────────┘  └───────────────────┘ │
│                                              │
└──────────────────────────────────────────────┘
```

### Layout Constants

| Token | Value | Usage |
|---|---|---|
| `appBarHeight` | `56px` | All screens |
| `tabBarHeight` | `48px` | InspectorScreen |
| `sideListWidth` | `480px` | Results + category list panels |
| `drawerWidth` | `360px` | AI settings drawer |
| `controlBarHeight` | `52px` | Network tab control bar |
| `contentPadding` | `24px` | All screen content padding |
| `cardGap` | `8px` | Gap between cards in lists |
| `sectionGap` | `24px` | Between major sections |

---

## 10 · Icon Language

**Library:** Material Symbols (outlined weight 300 → 400 on hover/active).

Icon sizing:
| Context | Size |
|---|---|
| AppBar actions | 22px |
| Tab icons | 20px |
| List row icons | 18px |
| Inline badges | 14px |
| Stat card icons | 28px |

**Per-scanner icon mapping:**

| Scanner | Icon | Rationale |
|---|---|---|
| `sca_pubspec` | `inventory_2` | Package box |
| `sast_dart_analyzer` | `code` | Source code |
| `sast_semgrep` | `manage_search` | Pattern search |
| `mast_apktool` | `android` | Android manifest |
| `mast_mobsf` | `security` | Shield |
| `live_device` | `phone_android` | Physical device |
| `uiux` | `palette` | Design |
| `project_manifest` | `description` | Document |
| `host_audit` | `computer` | Machine |

**Per-severity icon mapping:**

| Severity | Icon | Color |
|---|---|---|
| Critical | `dangerous` | `#EF4444` |
| High | `warning` | `#F97316` |
| Medium | `error_outline` | `#EAB308` |
| Low | `info` | `#3B82F6` |
| Info | `help_outline` | `#6B7280` |

---

## 11 · Dark / Light Mode

**Default:** Dark mode. Security tools live in dark terminals; the UI should feel native.

### Dark Mode Surface Stack

```
Page Background   #0F172A  (slate-900)
─────────────────────────────────────
Surface           #1E293B  (slate-800)   ← cards, panels
─────────────────────────────────────
Surface Elevated  #334155  (slate-700)   ← hover, drawers
─────────────────────────────────────
Surface Overlay   #475569  (slate-600)   ← tooltips, menus
```

### Light Mode Surface Stack

```
Page Background   #F8FAFC  (slate-50)
─────────────────────────────────────
Surface           #FFFFFF               ← cards, panels
─────────────────────────────────────
Surface Elevated  #F1F5F9  (slate-100)  ← hover, drawers
─────────────────────────────────────
Surface Overlay   #E2E8F0  (slate-200)  ← tooltips, menus
```

### Mode-specific Rules

- **Borders:** Dark = `#334155` · Light = `#E2E8F0`
- **Severity chips:** Same colors in both modes (sufficient contrast on respective surfaces — verify)
- **Code blocks:** Always use dark code-bg (`#1E293B`) in both modes — code should always look like a terminal
- **Shadows:** Dark mode: use surface stepping, minimal shadow · Light mode: shadows at all elevation levels

---

## 12 · Accessibility

| Rule | Requirement |
|---|---|
| Text contrast | Minimum **4.5:1** normal, **3:1** large text (WCAG AA) |
| Severity not color-only | Always pair color with icon + label |
| Touch targets (desktop) | Minimum **40×40px** for clickable elements |
| Focus ring | 2px accent color, 2px offset — never remove outline |
| Keyboard nav | All panels navigable: Tab, Arrow keys for lists, Enter to select |
| Screen reader | `Semantics` widget on all interactive elements |
| Reduced motion | Check `MediaQuery.of(ctx).disableAnimations` |
| Language | RTL support via `Directionality` — Arabic locale included |

---

## 13 · Voice & Tone

### Principles

| Tone | Do | Don't |
|---|---|---|
| **Direct** | "3 critical issues found" | "We detected some potential security concerns" |
| **Precise** | "CVE-2024-4823 · CVSS 9.8 · Affected: dio <5.4.0" | "A serious vulnerability was found" |
| **Actionable** | "Update `dio` to `^5.4.0` to fix this." | "Consider updating your dependencies" |
| **Non-alarmist** | Severity rating tells the story — copy stays calm | "DANGER! CRITICAL SECURITY BREACH!" |

### UI Copy Patterns

| Context | Pattern |
|---|---|
| Empty state (clean scan) | "No findings. Your code looks clean." |
| Empty state (no target) | "Drop a folder, APK, or paste a Git URL to begin." |
| Scanner unavailable | "semgrep not found. Install with: `pip install semgrep`" |
| Progress | "Analyzing 128 Dart files…" |
| AI response streaming | No "Thinking…" label — token stream starts immediately |
| Error | "[scanner name] failed: [raw error message]" |

---

## 14 · Secureapps-Specific Patterns

### The Severity Gradient Rule
In any grouped view, always sort `critical → high → medium → low → info`. Never alphabetical or chronological.

### The Evidence Rule
Every finding that has a `filePath` **must** show the evidence code block — even if it's just the surrounding 3 lines. Findings without evidence feel untrustworthy.

### The RuleId Anchor
Every finding's `ruleId` (e.g., `VBY-SEC-001`, `HOST-FL-001`, `CVE-2024-4823`) is rendered in `code-sm`, styled as a clickable badge that links to documentation. The ruleId is the persistent identifier — more stable than the title.

### The "All Clean" State
When a scanner section has zero findings, show a **green checkmark card** with text: `"[scanner name] — No issues found."` Never leave the section empty — the absence of findings is a positive result and should be celebrated.

### The AI Context Link
The **"Ask AI"** button on `CveDetailPanel` is the primary AI entry point. It auto-populates:
```
[Finding context block]
CVE: {cveId}
Rule: {ruleId}
Severity: {severity}
Package: {affectedPackage} {affectedVersion}
Evidence: {evidence}

Explain this vulnerability and how to fix it in a Flutter/Dart project.
```

---

## 15 · Dart Token Reference

**`lib/ui/theme/tokens.dart`** — single source of truth for all primitive values.

```dart
class SecureappsTokens {
  // Brand
  static const seed = Color(0xFF6750A4);        // Material 3 seed

  // Severity — Primary
  static const critical = Color(0xFFEF4444);
  static const high     = Color(0xFFF97316);
  static const medium   = Color(0xFFEAB308);
  static const low      = Color(0xFF3B82F6);
  static const info     = Color(0xFF6B7280);

  // Severity — Surface (10% opacity)
  static const criticalSurface = Color(0x19EF4444);
  static const highSurface     = Color(0x19F97316);
  static const mediumSurface   = Color(0x19EAB308);
  static const lowSurface      = Color(0x193B82F6);
  static const infoSurface     = Color(0x196B7280);

  // Success
  static const success = Color(0xFF4ADE80);
  static const successDark = Color(0xFF16A34A);

  // Radius
  static const radiusXs = 4.0;
  static const radiusSm = 6.0;
  static const radiusMd = 10.0;
  static const radiusLg = 16.0;
  static const radiusFull = 999.0;

  // Spacing
  static const space1  = 4.0;
  static const space2  = 8.0;
  static const space3  = 12.0;
  static const space4  = 16.0;
  static const space6  = 24.0;
  static const space8  = 32.0;
  static const space12 = 48.0;
  static const space16 = 64.0;

  // Legacy aliases (keep for backward compat)
  static const spaceXs = space1;
  static const spaceSm = space2;
  static const spaceMd = space4;
  static const spaceLg = space6;
  static const spaceXl = space8;

  // Layout
  static const sideListWidth   = 480.0;
  static const drawerWidth     = 360.0;
  static const appBarHeight    = 56.0;
  static const tabBarHeight    = 48.0;
  static const controlBarHeight = 52.0;
  static const contentPadding  = 24.0;
  static const cardGap         = 8.0;
}
```

---

## 16 · Category Reference

| Category ID | Label | Color | Icon |
|---|---|---|---|
| `sca` | SCA | `#A78BFA` | `inventory_2` |
| `sast` | SAST | `#60A5FA` | `code` |
| `mast` | MAST | `#F97316` | `android` |
| `uiux` | UI/UX | `#4ADE80` | `palette` |
| `runtime` | Runtime | `#FACC15` | `phone_android` |
| `host` | Host | `#94A3B8` | `computer` |

---

## 17 · Anti-Patterns to Avoid

| Anti-pattern | Why |
|---|---|
| Using color alone for severity | Fails accessibility; always pair with icon + text |
| Generic `Card` without left-border accent | Loses scanner/severity identity in lists |
| Modal-heavy flows | Security data should be inline + explorable, not gated behind dialogs |
| Disabling dark mode | The core audience works in dark environments; dark is the primary mode |
| Truncating CVE IDs or ruleIds | These are the primary identifiers — never ellipsize them |
| Vague empty states | Every empty state must explain what it means (clean = good; no scan = actionable) |
| Mixing `JetBrains Mono` and `Roboto` in the same UI block | Creates visual noise; use IBM Plex Sans for prose, JetBrains Mono for code/data |
| Shadow-only elevation in dark mode | Use surface color stepping instead |

---

## 18 · Light Mode (Silver Canvas)

The Light Mode uses a **silver-gray canvas** (#E8E8E8) with **white card surfaces** (#FFFFFF) for well-lit environments.

### Surface Strategy (Light Mode)

| Role | Color | Usage |
|---|---|---|
| Canvas | `#E8E8E8` | Page background |
| Card/Panel | `#FFFFFF` | Primary containers, cards |
| Popover/Modal | `#F5F5F5` | Elevated overlays |
| Input fields | `#F5F5F5` | Text input backgrounds |
| Hover state | `#EDE9FE` | Purple-tinted hover |
| Code evidence | `#1E1E2E` | Near-black (same as dark mode) |

### Light Mode Tokens

```
background: #E8E8E8
surface: #FFFFFF
on-surface: #1E1E2E
on-surface-variant: #52525B
outline: #A1A1AA
outline-variant: #D4D4D8
primary: #6D28D9
on-primary: #FFFFFF
primary-container: #EDE9FE
secondary: #8B5CF6
secondary-container: #F3E8FF
tertiary: #6750A4
tertiary-container: #EDE9FE
error: #DC2626
error-container: #FEE2E2
muted: #71717A
accent: #7c3aed
border: #D4D4D8
hover-bg: #EDE9FE
```

### Elevation (Light Mode)

Uses **ambient shadows** instead of tonal stepping:

| Level | Shadow | Usage |
|---|---|---|
| Elevation-1 | `0 1px 3px rgba(0,0,0,0.08)` | Cards |
| Elevation-2 | `0 4px 12px rgba(0,0,0,0.12)` | Hover states |
| Elevation-3 | `0 12px 40px rgba(0,0,0,0.16)` | Dialogs |
| Elevation-4 | `0 20px 60px rgba(0,0,0,0.20)` | Modals |

### Semantic Severity (Light Mode Adjusted)

- **Backgrounds:** 8% opacity of the base color on white
- **Borders:** 25% opacity of the base color
- **Icons/Text:** 100% opacity

---

## 19 · Component Library (21st.dev / shadcn/ui)

All components follow the **shadcn/ui** pattern: composable, accessible, built on Radix UI primitives. Source: [21st.dev](https://21st.dev).

### Button

| Variant | Style |
|---|---|
| **Primary** | Solid `#7c3aed` bg, white text, `radius-sm` (6px) |
| **Secondary** | Transparent bg, `#7c3aed` border, `#7c3aed` text |
| **Ghost** | Transparent, hover:bg-purple-50 (light) / hover:bg-purple-900/30 (dark) |
| **Destructive** | Solid `#DC2626` bg, white text |

### Card

- Light: White bg, `1px #D4D4D8` border, `radius-md` (10px), shadow elevation-1
- Dark: `#1E293B` bg, `1px #4a4455` border, no shadow (tonal elevation)
- Left accent border: `3px` severity color

### Badge / Severity Chip

- Pill shape (`radius-full`)
- 8% severity bg + 25% severity border + 6px dot indicator (light)
- 10% severity bg + 30% severity border + 6px dot indicator (dark)
- `label-sm` UPPERCASE, `0.06em` spacing

### Input

- Light: White bg, `#D4D4D8` border, `radius-md`
- Dark: `#1E293B` bg, `#4a4455` border, `radius-md`
- Focus: `2px ring #7c3aed` (light) / `2px ring #d2bbff` (dark), ring-offset-2
- Placeholder: `#A1A1AA` (light) / `#94A3B8` (dark)

### Table

- Header: `#F5F5F5` bg (light) / `#222a3d` bg (dark), `label-sm` UPPERCASE
- Row hover: `#EDE9FE` purple tint (light) / `#222a3d` (dark)
- Row border-bottom: `#E8E8E8` (light) / `#4a4455` (dark)

### Tabs

- Underline indicator style
- Active: `#7c3aed` underline (light) / `#d2bbff` underline (dark), semibold text
- Inactive: `#71717A` text (light) / `#94A3B8` text (dark)

### Toggle / Switch

- Off: `#D4D4D8` track, white thumb (light) / `#4a4455` track, `#ccc3d8` thumb (dark)
- On: `#7c3aed` track, white thumb
- Spring easing: `cubic-bezier(0.34, 1.56, 0.64, 1)`, 250ms

### Dialog / Modal

- Overlay: `rgba(0,0,0,0.5)` backdrop-blur-sm (light) / `rgba(0,0,0,0.6)` (dark)
- Content: White bg, shadow-xl (light) / `#171f33` bg (dark)
- Enter: fade-in + scale 0.95→1, 200ms ease-out

### Tooltip

- Light: `#1E1E2E` bg, white text
- Dark: `#334155` bg, `#dae2fd` text
- Fade-in 150ms ease-out

### Code Block

- `#1E1E2E` (light) / `#0D1117` (dark) background — always dark
- `#E2E8F0` (light) / `#C9D1D9` (dark) text
- JetBrains Mono `code-md`
- Line numbers in muted color

---

*Secureapps Design System · v2.0 · 2026*
*Added Light Mode, 21st.dev/shadcn/ui component specs*
*Maintained alongside `lib/ui/theme/tokens.dart` — keep both in sync.*
