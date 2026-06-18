---
name: ui-motion-animation-color
description: Guidelines and best practices for implementing premium motion, animations, and accessible color systems in Flutter. Covers implicit vs. explicit animations, micro-interaction timings, performance optimization (RepaintBoundary, const subtrees), HSL color tailoring, dark/light themes, WCAG accessibility contrast, and modern Flutter APIs (withValues instead of withOpacity). Use this skill when designing transitions, implementing hover/gesture animations, or structuring color schemes.
---

# UI Motion, Animations, and Color Systems in Flutter

This guide establishes the rules and best practices for creating delightful, performant, and accessible interfaces in Flutter using motion, animation, and harmonious colors.

---

## 1. Premium Color Systems

Colors are not just decorative; they establish hierarchy, brand identity, and accessibility.

### Harmonious HSL Tailoring
Avoid using raw random hex colors. Prefer structured HSL (Hue, Saturation, Lightness) variations. This allows you to generate matching accents, borders, and backgrounds by shifting lightness or saturation while keeping the hue stable.

```dart
// Example of establishing semantic colors with HSL shifting
class BrandColors {
  static const primaryHue = 210.0; // Clean blue hue
  
  static Color get primary => HSLColor.fromAHSL(1.0, primaryHue, 0.85, 0.50).toColor();
  static Color get primaryHover => HSLColor.fromAHSL(1.0, primaryHue, 0.90, 0.42).toColor();
  static Color get primaryContainer => HSLColor.fromAHSL(1.0, primaryHue, 0.40, 0.95).toColor();
  static Color get primaryBorder => HSLColor.fromAHSL(1.0, primaryHue, 0.50, 0.85).toColor();
}
```

### Modern Opacity API (`withValues`)
> [!IMPORTANT]
> Always use `color.withValues(alpha: ...)` instead of the deprecated `color.withOpacity(...)` to avoid floating-point precision loss and comply with Flutter 3.22+ specifications.

```dart
// CORRECT
final hoverColor = Theme.of(context).colorScheme.primary.withValues(alpha: 0.12);

// INCORRECT (Deprecated)
final hoverColor = Theme.of(context).colorScheme.primary.withOpacity(0.12);
```

### WCAG Contrast Accessibility
All text and functional icons must satisfy the Web Content Accessibility Guidelines (WCAG 2.1) contrast ratios:
- **Normal Text**: At least **4.5:1** contrast ratio against the background (AA standard).
- **Large Text / Icons**: At least **3.0:1** contrast ratio (AA standard).
- For AAA level readability, prefer **7.0:1** for normal text and **4.5:1** for large text.
- Never use light gray text on white containers or dark gray text on dark gray panels. Always verify foreground vs. background contrast.

### Light / Dark Theme Matching
Ensure light and dark modes are not just inverted colors. Dark mode should use desaturated accents to prevent eye strain and maintain readability. Dark mode surfaces should use subtle depth elevation colors (e.g. `surfaceContainerHighest` or `surfaceContainerLowest`) rather than absolute pure pitch black `#000000` for all backgrounds.

---

## 2. Motion Timings and Curves

Motion should guide the user's focus, not delay their interaction.

### The Timing Budget
- **Micro-interactions (Hovers, Toggles, Switches)**: **100ms – 150ms**. Must feel instantaneous and tactile.
- **Medium Transitions (Dialogs, Sidebars, Bottom Sheets)**: **200ms – 250ms**. Smooth but fast.
- **Large Page Navigation (Route Slides, Shared Axes)**: **300ms – 375ms**. Broad movement needs slightly more time to prevent visual jarring.

### Easing Curves
Never use linear transitions for UI elements. Linear motion feels robotic and unnatural.
- **Entering Elements (Fade-in, scale-up)**: Use `Curves.easeOut` or `Curves.easeOutCubic`. They start fast to feel responsive, then decelerate smoothly.
- **Exiting Elements**: Use `Curves.easeIn` or `Curves.easeInCubic`. They start slow, then accelerate off-screen.
- **Continuous Actions (Toggles, expands)**: Use `Curves.easeInOutCubic` or `Curves.fastOutSlowIn` for a natural rise and fall.

---

## 3. Flutter Animation Paradigms

Choose the right animation tool to keep your codebase clean and performant.

```mermaid
graph TD
    Start[Need an animation?] --> IsStateful{Is it driven by a single value shift e.g. hover state?}
    IsStateful -- Yes --> Implicit[Implicit Animations: AnimatedContainer, AnimatedOpacity, AnimatedDefaultTextStyle]
    IsStateful -- No --> NeedsControl{Does it need to repeat, chain, pause, or reverse?}
    NeedsControl -- Yes --> Explicit[Explicit Animations: AnimationController, Tween, ScaleTransition, FadeTransition]
    NeedsControl -- No --> Builder[AnimatedBuilder / Custom Painters]
```

### Implicit Animations (Preferred for Hover/Simple UI state)
Implicitly animated widgets manage their own state and controllers. You only change a property value (e.g., width, height, color) and rebuild.

```dart
// Implementing a smooth hover card with implicit animations
class QuickHoverCard extends StatefulWidget {
  const QuickHoverCard({required this.child, required this.onTap, super.key});
  final Widget child;
  final VoidCallback onTap;

  @override
  State<QuickHoverCard> createState() => _QuickHoverCardState();
}

class _QuickHoverCardState extends State<QuickHoverCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          transform: Matrix4.identity()..scaleByDouble(_isHovered ? 1.02 : 1.0),
          transformAlignment: Alignment.center,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _isHovered 
                ? theme.colorScheme.primaryContainer.withValues(alpha: 0.15)
                : theme.colorScheme.surface,
            border: Border.all(
              color: _isHovered 
                  ? theme.colorScheme.primary 
                  : theme.colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
```

### Explicit Animations ( Chained or Continuous Motion)
Explicit animations require an `AnimationController` and a `StatefulWidget` to manage its lifecycle.

```dart
class PulsingAIIcon extends StatefulWidget {
  const PulsingAIIcon({super.key});

  @override
  State<PulsingAIIcon> createState() => _PulsingAIIconState();
}

class _PulsingAIIconState extends State<PulsingAIIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat(reverse: true);
    
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: const Icon(Icons.auto_awesome, color: Colors.blueAccent),
    );
  }
}
```

---

## 4. Animation Performance Optimization

Poorly written animations will cause layout passes, rendering lag, and battery drain.

### Avoid Animating Layout Properties
Animating properties like `height`, `width`, `margin`, or `padding` forces Flutter to run a **Layout Pass** on every frame. Instead, animate `Transform` properties (scale, translation, rotation) or use `Opacity`. These are handled directly during the **Paint Pass**, which is significantly faster.

```dart
// BAD: Forces layout changes on every frame
AnimatedContainer(
  duration: const Duration(milliseconds: 150),
  width: _isExpanded ? 200 : 100, // triggers layout rebuilds
  child: const MyWidget(),
);

// GOOD: Handled during paint
AnimatedContainer(
  duration: const Duration(milliseconds: 150),
  transform: Matrix4.identity()..scale(_isExpanded ? 2.0 : 1.0), // paint-only transformation
  child: const MyWidget(),
);
```

### Utilize `RepaintBoundary`
For complex subtrees that animate continuously (like custom charts, loading wheels, or particles), wrap them in a `RepaintBoundary`. This tells Flutter to cache the rendered pixels and avoid repainting the rest of the screen.

```dart
RepaintBoundary(
  child: ComplexLottieOrCustomPainterAnimation(),
)
```

### Keep Static Subtrees Out of Animated Builders
When using `AnimatedBuilder`, pass the static part of the widget tree into the `child` argument. This ensures that only the animated properties rebuild, while the static widgets remain cached.

```dart
// GOOD
AnimatedBuilder(
  animation: _controller,
  child: const ExpensiveStaticWidget(), // Rebuilds 0 times
  builder: (context, staticChild) {
    return Transform.rotate(
      angle: _controller.value * 2.0 * math.pi,
      child: staticChild, // Rendered without rebuild
    );
  },
);
```
