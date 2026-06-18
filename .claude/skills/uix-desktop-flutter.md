---
name: flutter-desktop-ux
description: Guidance for building professional Flutter Desktop UIs (Windows, macOS, Linux) that actually feel native to a mouse-and-keyboard, multi-window environment rather than a stretched-out phone screen. Covers adaptive/responsive layout breakpoints, hover states, keyboard shortcuts, context menus, scrollbar behavior, multi-column information architecture, dashboard density, and platform-native look-and-feel (fluent_ui, macos_ui). Use this whenever building or reviewing a Flutter desktop screen, dashboard, settings panel, or any widget tree targeting Windows/macOS/Linux — especially when the user mentions hover effects, right-click menus, keyboard shortcuts, window resizing, sidebars, multi-pane layouts, or says a desktop UI "feels like a mobile app" or "feels templated/generic." Also trigger for color palette and visual identity decisions on desktop UI, since most AI-generated Flutter interfaces default to the same handful of dark-purple/indigo gradients — this skill pushes toward deliberate, named palettes instead.
---

# Flutter Desktop UX

## Why desktop is a different problem, not a bigger phone

A phone UI is built around one hand, one thumb's reach, and one task at a time. Desktop has a precise pointer, a keyboard sitting right there, and a user who expects to do several things in parallel across a window they can resize to whatever shape they want. Porting mobile patterns straight to desktop is the single biggest tell that a Flutter app wasn't actually designed for desktop — it shows up as giant tap targets that waste space, no hover feedback so buttons feel dead until clicked, bottom nav bars instead of a persistent sidebar, and modals that take over the whole window for what should be a side panel.

Every section below exists to close one of those gaps. Read the ones relevant to the task at hand; this file is organized so you can jump to what's needed rather than reading start to finish.

## 1. Adaptive & responsive layout

The goal isn't just "doesn't overflow" — it's that the layout should feel intentionally composed at 900px, at 1440px, and at an ultrawide 3440px, not like the same design with extra whitespace stapled on.

**Breakpoints that actually matter for desktop** (not the phone/tablet/desktop trio most responsive tutorials use):

```dart
class DesktopBreakpoints {
  static const compact = 900.0;   // single column, sidebar becomes a drawer
  static const medium = 1200.0;   // sidebar + single content pane
  static const expanded = 1600.0; // sidebar + content + persistent detail pane
  static const wide = 1920.0;     // same as expanded but with max-width content to avoid line-length sprawl
}
```

Don't just hide/show widgets at these thresholds — change what the layout *is*. Below `medium`, a three-pane master-detail-inspector layout should collapse to a navigable single pane (push detail as a new "page" within the same window), not just squeeze all three panes into a third of the width each.

`LayoutBuilder` is the right primitive for this, reacting to the actual available space rather than `MediaQuery.of(context).size`, which is the full window/screen, not the space a specific widget has after its parent's padding and siblings:

```dart
LayoutBuilder(
  builder: (context, constraints) {
    if (constraints.maxWidth < DesktopBreakpoints.medium) {
      return const _CompactLayout();
    } else if (constraints.maxWidth < DesktopBreakpoints.expanded) {
      return const _StandardLayout();
    }
    return const _WideLayout();
  },
)
```

**On resize, debounce expensive rebuilds.** Dragging a window edge fires constraint changes on every frame. If a breakpoint change triggers something costly (re-fetching data, recalculating a chart layout), wrap it in a short debounce rather than reacting on every pixel.

## 2. Input handling: hover, keyboard, right-click, scroll

This is the category that most separates a "Flutter app that runs on desktop" from a "Flutter desktop app." Mouse-and-keyboard users notice *immediately* when these are missing, even if they can't articulate why something feels off.

### Hover states

Every interactive element needs a hover state, full stop. A button, list row, or card that looks identical before and during hover reads as broken to anyone used to a real desktop OS. `MouseRegion` is the primitive; for anything beyond a single color shift, drive it with `AnimatedContainer` or an `AnimationController` so the transition is smooth rather than an instant snap:

```dart
class HoverableCard extends StatefulWidget {
  const HoverableCard({required this.child, required this.onTap, super.key});
  final Widget child;
  final VoidCallback onTap;

  @override
  State<HoverableCard> createState() => _HoverableCardState();
}

class _HoverableCardState extends State<HoverableCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          transform: Matrix4.identity()..scale(_isHovered ? 1.02 : 1.0),
          decoration: BoxDecoration(
            color: _isHovered ? null : null, // derive from theme, see section 4
            boxShadow: _isHovered
                ? [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 12, offset: const Offset(0, 4))]
                : [],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
```

120–150ms is the sweet spot for hover transitions — fast enough to feel responsive, slow enough to not feel like a flicker. Don't set `SystemMouseCursors.basic` on clickable things and don't forget `SystemMouseCursors.click` on them; this one-line omission is extremely common and makes a whole interface feel unfinished.

### Keyboard shortcuts

Desktop users expect `Ctrl+S` (or `Cmd+S` on macOS) to save, `Ctrl+Z`/`Ctrl+Shift+Z` to undo/redo, `Tab`/`Shift+Tab` to move focus, and `Esc` to dismiss. Use `Shortcuts` + `Actions` rather than raw `RawKeyboardListener` — it composes properly with focus and lets different parts of the tree register their own bindings without stepping on each other:

```dart
Shortcuts(
  shortcuts: {
    LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyS):
        const SaveIntent(),
    LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyS):
        const SaveIntent(), // macOS uses Cmd, not Ctrl
  },
  child: Actions(
    actions: {
      SaveIntent: CallbackAction<SaveIntent>(onInvoke: (_) => _save()),
    },
    child: Focus(autofocus: true, child: child),
  ),
)
```

Handle the Ctrl-vs-Cmd split explicitly rather than assuming one platform; check `Platform.isMacOS` if a single shortcut set needs to branch, or just register both key combinations as shown above.

### Context menus (right-click)

A right-click menu that mirrors what's actually possible on the selected item is one of the fastest ways to make an app feel native. There's no single official Flutter widget for this (unlike a `PopupMenuButton` which is single-click-driven), so the common pattern is a `GestureDetector.onSecondaryTapDown` that captures the tap position and shows a `PopupMenuButton`'s menu manually via `showMenu`:

```dart
GestureDetector(
  onSecondaryTapDown: (details) => _showContextMenu(context, details.globalPosition),
  child: child,
)

void _showContextMenu(BuildContext context, Offset position) {
  showMenu(
    context: context,
    position: RelativeRect.fromLTRB(position.dx, position.dy, position.dx, position.dy),
    items: [
      const PopupMenuItem(value: 'rename', child: Text('Rename')),
      const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
      const PopupMenuDivider(),
      const PopupMenuItem(value: 'delete', child: Text('Delete')),
    ],
  ).then((value) {
    if (value != null) _handleContextAction(value);
  });
}
```

Keep the menu's contents *contextual* — a context menu with options that don't apply to what was clicked is worse than no context menu at all.

### Scrollbars

On desktop, scrollbars should be visible by default (not the auto-hiding mobile style) and draggable. Wrap scrollable regions in `Scrollbar` with `thumbVisibility: true` and a `ScrollController` so users can grab and drag the thumb directly:

```dart
Scrollbar(
  controller: _scrollController,
  thumbVisibility: true,
  trackVisibility: true,
  child: ListView(controller: _scrollController, children: items),
)
```

For very large lists (think a dashboard with thousands of rows), pair this with `ListView.builder` so the scrollbar's draggability doesn't come at the cost of building everything up front.

## 3. Information architecture: density without chaos

Desktop's extra width is an invitation to show more at once — but "more on screen" only helps if it's organized, not just crammed in.

**Three-pane master-detail-inspector** is the workhorse layout for anything resembling a dashboard or content-management tool: a navigation sidebar, a list/grid of items, and a detail or inspector pane for whatever's selected. `Row` with `Expanded`/fixed-width children handles the static version; for a pane the user can resize, look at packages like `multi_split_view` rather than hand-rolling drag-to-resize logic.

**Multi-window is a deliberate decision, not a default.** The `desktop_multi_window` package lets a Flutter desktop app spawn genuinely separate OS windows (each with its own engine instance) — appropriate for things like "pop this chart out into its own window" or a separate settings window, but it adds real complexity (each window needs its own way to receive state updates, since they don't share a widget tree). Reach for it only when the user need is concretely "I want this open in two places," not as a way to avoid solving a layout problem within one window.

**Dashboards should group by question, not by data source.** If a screen mixes a status indicator, three KPI numbers, and a time-series chart, group them by the question someone's actually asking ("is everything healthy right now," "is performance trending up or down") rather than by the order data happens to come back from an API. The CustomPainter / canvas charts mentioned elsewhere in this context (e.g. arc gauges) should sit in the "right now" cluster, not in a generic charts section.

## 4. Platform-native feel and visual identity

### fluent_ui and macos_ui

These packages exist to make a Flutter app pick up the actual control vocabulary of a platform — Fluent Design's command bars and `ContentDialog`s on Windows, macOS's sidebar/toolbar conventions and traffic-light-aware window chrome on Mac — rather than rendering Material widgets everywhere regardless of host OS. Pull one in when an app needs to feel like it *belongs* on a specific platform; for a cross-platform desktop app that wants one consistent identity across Windows/macOS/Linux instead, a well-executed custom Material 3 theme is usually the better call than fighting two different native widget sets into agreement.

### Don't default to the same dark-purple gradient every AI-generated Flutter app uses

This is worth calling out directly because it's an extremely common failure mode: ask for "a polished dark dashboard" and the reflexive answer is `#1A1A2E` background, an indigo-to-violet gradient accent, and a single bright cyan highlight — on every single project, regardless of what the project actually is. That's a default, not a design decision, and it's exactly what makes Flutter desktop UIs look interchangeable.

The fix isn't "don't use dark mode" or "don't use purple" specifically — it's to pick a real, named palette system the way Google, Apple, and Microsoft actually do, and derive every color in the app from it instead of eyeballing hex codes:

- **Material You / Material 3** generates a full tonal palette (13 tones per color, from near-black to near-white) from a single seed color via `ColorScheme.fromSeed(seedColor: ...)`. The seed should come from the subject of the app — what is this product actually about? — not from "what looks techy."
- **Apple's semantic color system** doesn't hardcode hex values into views at all; it names roles (`systemBackground`, `secondaryLabel`, `separator`) and lets each role resolve differently in light/dark mode and across contrast settings. The closest Flutter equivalent is defining your own semantic `ColorScheme` extension with named roles (`surfaceElevated`, `dangerAction`, `successIndicator`) rather than scattering raw `Color(0xFF...)` literals through the widget tree.
- **Fluent Design's accent system** picks one accent color and computes lighter/darker steps from it, used consistently for focus rings, primary actions, and selection states — one deliberate accent, applied consistently, beats three competing "accent" colors fighting for attention.

In practice: name 4–6 actual colors as a real palette before writing any widget code (background, surface, primary text, secondary text, one accent, one semantic state color like success/error), and have a one-sentence reason for each one tied to what the app is — a solar monitoring dashboard reaching for warm amber/gold accents against a near-black background reads as deliberate ("Void Energy," dark space punctuated by warm light) in a way that a generic indigo gradient never does, because the choice came from the subject instead of from habit. See the `frontend-design` skill for the fuller version of this process (token systems, typography pairing, avoiding templated AI-design defaults) — it's worth consulting alongside this skill for any screen where visual identity matters, not just layout mechanics.

### Performance on large surfaces

Desktop screens render more pixels and more widgets per screen than mobile, so rebuild discipline matters more here, not less. The usual suspects: keep `setState` calls scoped to the smallest widget that needs to change rather than at a page root (split a screen into smaller `StatefulWidget`s rather than one large one with many fields), use `const` constructors wherever a widget's inputs don't change, and reach for `RepaintBoundary` around any custom-painted widget (charts, gauges, anything using `CustomPainter`) so its repaints don't cascade into repainting neighboring static content.

## Quick reference: what to check before calling a desktop screen done

This isn't a rigid checklist to mechanically tick off — it's a set of questions worth actually asking, because each one maps to a gap mobile-first thinking tends to leave behind:

- Does every clickable element show a visible hover state, and does the cursor change to a pointer over it?
- Does the layout *restructure* (not just resize) across at least three meaningfully different window widths?
- Are there keyboard shortcuts for the two or three most common actions, and do they account for Ctrl vs Cmd?
- Where would a right-click plausibly be useful (list items, cards, anything with multiple actions), and is there a context menu there?
- Is the scrollbar visible and draggable rather than auto-hiding mobile-style?
- Could the color palette be described as 4-6 specific named colors with a reason for each, or did it come from habit?