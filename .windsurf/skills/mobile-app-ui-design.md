---
name: mobile-app-ui-design
version: 2.0
description: >
  Expert guide for designing production-ready mobile app UI/UX screens, flows, and components.
  This skill enforces the 7 Pillars of UX (Morville's Honeycomb), 5 Must-Have UI Design Skills,
  and proven patterns from top-tier apps. Use for any mobile interface work.
---

# Mobile App UI/UX Design Skill v2.0

A comprehensive framework for creating professional, polished mobile app interfaces that follow the **7 Pillars of UX Design** (Peter Morville's Honeycomb) and **5 Must-Have UI Design Skills** used by top design teams at Airbnb, Duolingo, Spotify, Revolut, and Apple.

---

## Core Philosophy

> **"Every pixel must earn its place. Every animation must communicate. Every color must guide."**

Before designing anything, answer three questions:
1. **What is the user trying to accomplish?** (reduce friction to that goal)
2. **How should this make the user feel?** (trust, delight, confidence, calm)
3. **What's the one thing they should notice first?** (visual hierarchy)

---

## The 7 Pillars of UX (Morville's Honeycomb)

| Pillar | Question to Ask | Design Action |
|--------|----------------|---------------|
| **1. Useful** | Does it solve a real user problem? | Validate needs before designing. Map every feature to a validated pain point. |
| **2. Usable** | Can users accomplish goals efficiently? | Follow Nielsen's 5 components: Learnability, Efficiency, Memorability, Error recovery, Satisfaction. |
| **3. Findable** | Can users locate what they need? | Clear navigation, search, breadcrumbs. Information architecture > visual polish. |
| **4. Credible** | Do users trust this product? | Consistent branding, professional copy, social proof, security indicators, accurate data. |
| **5. Desirable** | Do users WANT to use this? | Emotional design, brand personality, micro-interactions, delight moments, aesthetic appeal. |
| **6. Accessible** | Can EVERYONE use this? | WCAG 2.1 AA minimum. Screen readers, color blindness, motor impairments, cognitive load. |
| **7. Valuable** | Does this advance business goals? | Balance user needs with business objectives. Measure: engagement, retention, conversion. |

**Critical Insight:** A product can be usable but not useful, or desirable but not credible. **All seven pillars must be satisfied simultaneously.**

---

## The 5 Must-Have UI Design Skills

### Skill 1: Visual Hierarchy & Information Architecture
- **F-Pattern & Z-Pattern:** Users scan in predictable paths. Place key content accordingly.
- **Size Contrast:** The most important element should be the largest.
- **Whitespace as Structure:** Empty space defines relationships between elements.
- **Proximity Law:** Related items grouped together; unrelated items separated.
- **Progressive Disclosure:** Show only what's needed, reveal details on demand.

### Skill 2: Typography Mastery
- **One font family** (two max, with clear hierarchy purpose).
- **Maximum 4 font sizes** and **2 font weights**.
- **Monospace variants** for large numbers (prices, stats, metrics).
- **Create hierarchy with size, weight, and opacity** — not just bold everything.
- **Keep text containers under 600px wide** for readability.
- **Line height:** 1.5 for body, 1.2 for headings.
- **Letter spacing:** Tighten for large headings (-0.02em), normal for body.

### Skill 3: Color Theory & Application
- **60/30/10 Rule:**
  - 60% — neutral base (background)
  - 30% — complementary color (text, secondary elements)
  - 10% — brand/accent color (CTAs, key indicators)
- **Opacity variations** of neutral for text hierarchy: 100% headings, 80% body, 60% secondary.
- **Accent at 5% opacity** for secondary buttons and subtle card highlights.
- **Tinted shadows** — match shadow color to background, never pure gray/black on colored backgrounds.
- **Save strong colors** (red, green) for meaningful moments — overuse kills hierarchy.
- **Semantic color consistency:** Red = error/destructive, Green = success, Blue = info/link, Yellow = warning.

### Skill 4: Spacing & Layout Systems
- **8-Point Grid System:** All spacing divisible by 8 or 4 (8, 12, 16, 24, 32, 48, 64, 80, 96).
- **Relationship-based spacing:** Related elements closer, unrelated further apart.
- **Multiplier rule:** If related text is 16px apart, next group gap = 2x (32px).
- **Section vertical padding:** Minimum 80-96px (160px for major sections).
- **Card internal padding:** 24-32px baseline.
- **Larger text = larger spacing needed.**
- **Baseline grid:** Align all text to a consistent baseline for visual rhythm.

### Skill 5: Interaction Design & Micro-interactions
- **Thumb Zone:** Primary actions in bottom 1/3 of screen.
- **Tap targets minimum 44x44pt** (Apple) or **48x48dp** (Android).
- **Micro-interactions communicate state:** Loading, success, error, hover, focus.
- **Transitions:** 150-300ms for UI feedback, 200-500ms for page transitions.
- **Haptic feedback** for important actions (success, error, confirmation).
- **Loading states** never blank — skeleton screens, progress indicators, shimmer effects.

---

## Design Process (5 Steps)

### Step 1: Understand the Context
- What type of app? Who is the user? What's the primary action?
- What industry design conventions apply?

### Step 2: Structure First (UX Lens)
- Map user flow (before/after screens).
- Identify MVP elements only.
- Place primary actions in **thumb zone** (bottom 1/3).
- Follow **F-pattern** reading order.
- Reduce interaction cost: expose content directly.
- Turn empty states into opportunities.

### Step 3: Apply Visual Design (UI Lens)
- **Typography:** 4 sizes max, 2 weights, hierarchy via size/weight/opacity.
- **Color:** 60/30/10 rule, tinted shadows, semantic consistency.
- **Spacing:** 8-point grid, relationship-based, multiplier rule.
- **Shadows:** Soft, tinted to background.
- **Imagery:** Consistent style, color-coded categories, icons > text where possible.

### Step 4: Design for Emotion (Peak-End Rule)
- Users remember the **peak** (most intense moment) and the **end** (last impression).
- Design the peak: micro-animations, celebratory feedback, badges.
- Design the ending: summary card, progress affirmation.
- Add emotional feedback loops for success states (bounce, glow, sparkle).
- Celebrate small wins intentionally.

### Step 5: Polish & Details
- Subtle glow effects behind key elements.
- White inner shadows on primary buttons.
- 5% opacity primary-color borders on secondary elements.
- Micro-animations for state changes.
- Ensure tap targets >= 44x44pt.
- Check contrast ratios (WCAG 2.1 AA: 4.5:1 normal, 3:1 large).
- Design all states: error, empty, loading, success.

---

## Visual Design System

### Layout Grid
- **Mobile baseline:** 375px width (iPhone SE)
- **Grid:** 4-column or 6-column fluid
- **Margins:** 16px (mobile), 24px (tablet+)
- **Gutters:** 16px standard
- **Safe areas:** Respect iOS notch, Android status bar, bottom gesture bar

### Border Radius Scale
| Token | Value | Usage |
|-------|-------|-------|
| `radius-xs` | 4px | Badges, chips |
| `radius-sm` | 6-8px | Buttons, inputs |
| `radius-md` | 12-16px | Cards, modals |
| `radius-lg` | 20-24px | Bottom sheets |
| `radius-full` | 9999px | Pills, avatars |

### Elevation Scale
| Level | Light Mode Shadow | Dark Mode |
|-------|-------------------|-----------|
| Elevation-1 | `0 1px 3px rgba(0,0,0,0.08)` | Subtle tonal step |
| Elevation-2 | `0 4px 12px rgba(0,0,0,0.12)` | Medium tonal step |
| Elevation-3 | `0 12px 40px rgba(0,0,0,0.16)` | Deep tonal step |
| Elevation-4 | `0 20px 60px rgba(0,0,0,0.20)` | Modal depth |

---

## Smart UI Patterns

### Personalization by User Stage
- **New users:** simple welcome, guided setup, minimal options, progressive onboarding
- **Returning users:** personalized content, progress indicators, shortcuts
- **Power users:** advanced stats, dense information, gestures, shortcuts

### Form Design Best Practices
- **One question per screen** for mobile onboarding
- **Inline validation** — show errors immediately
- **Smart defaults** — pre-fill based on context
- **Input masks** for phone numbers, dates, credit cards
- **Keyboard types:** Email keyboard for emails, Number pad for codes
- **Auto-capitalize** appropriately

### Navigation Patterns
- **Bottom tab bar** for 3-5 primary destinations (iOS)
- **Navigation drawer** for 5+ destinations (Android)
- **Top tabs** for category switching
- **FAB** for the primary action
- **Gestures:** Swipe back, pull-to-refresh, swipe actions on lists

### Card Design Patterns
- **Standard card:** White/dark bg, 1px border, radius-md, subtle shadow
- **Interactive card:** Full-width tap target, ripple/press feedback
- **List card:** Horizontal with thumbnail, title, subtitle, action icon
- **Media card:** Image-first with overlay text, gradient fade at bottom
- **Stats card:** Large number (monospace), label, trend indicator, mini chart

---

## Accessibility Rules (WCAG 2.1 AA)

- **Contrast ratio:** 4.5:1 for normal text, 3:1 for large text and UI components
- **Color independence:** Never use color alone — always pair with icon, text, or pattern
- **Touch targets:** Minimum 44x44pt (iOS) / 48x48dp (Android)
- **Focus indicators:** Visible focus rings for keyboard navigation
- **Screen reader support:** Proper labels, headings hierarchy, alt text
- **Reduce motion:** Respect `prefers-reduced-motion`
- **Dynamic type:** Support system font scaling (up to 200%)
- **Color blindness:** Test with deuteranopia/protanopia simulators; use patterns/icons alongside color

---

## Anti-Patterns to Avoid

| Anti-Pattern | Do Instead |
|-------------|------------|
| Overusing flashy gradients | Use gradients sparingly, only for hero elements |
| More than 4 font sizes or 3 weights | Stick to 4 sizes, 2 weights max |
| Random spacing values | Use 8-point grid exclusively |
| Hiding key content behind extra taps | Expose content directly |
| CTAs outside thumb zone | Bottom 1/3 of screen |
| Generic empty states | Add illustration, explanation, and CTA |
| Sliders for precise data entry | Use text input +/- buttons |
| All information same visual weight | Use size, weight, color, spacing hierarchy |
| Emphasizing labels over values | Make values larger than labels |
| Pure gray/black shadows on colored bg | Tint shadows to match background hue |
| Cluttered screens with no breathing room | Use whitespace generously |
| Inconsistent icon styles | Stick to one icon style throughout |
| Missing loading states | Always show skeleton, spinner, or progress |
| Placeholder text as labels | Use floating labels or persistent labels |

---

## Implementation Guide

### Tech Stack
- **CSS Framework:** Tailwind CSS
- **Icons:** Lucide React
- **Charts:** Recharts
- **Animations:** Framer Motion (React), CSS transitions
- **Design tokens:** CSS custom properties

### Mobile-First Breakpoints
```
- Base: 375px (iPhone SE)
- sm: 640px (large phones)
- md: 768px (tablets)
- lg: 1024px (desktop)
```

### Component Patterns
```
Card:
  - bg-white dark:bg-slate-800
  - border border-gray-200 dark:border-gray-700
  - rounded-2xl (16px)
  - shadow-sm hover:shadow-md
  - p-6 (24px)

Button (Primary):
  - bg-purple-600 hover:bg-purple-700
  - text-white font-semibold
  - rounded-lg (8px)
  - h-12 (48px tap target)
  - px-6 py-3
  - active:scale-[0.98]

Input Field:
  - bg-gray-50 dark:bg-slate-800
  - border border-gray-300 dark:border-gray-600
  - rounded-lg (8px)
  - h-12 px-4
  - focus:ring-2 focus:ring-purple-500
```

### Animation Standards
| Type | Duration | Easing |
|------|----------|--------|
| Micro-interaction | 100-150ms | ease-out |
| UI feedback | 150-200ms | ease-in-out |
| Component transition | 200-300ms | cubic-bezier(0.4, 0, 0.2, 1) |
| Page transition | 300-500ms | ease-in-out |
| Skeleton shimmer | 1.5s | ease-in-out infinite |

---

## Design Checklist

### UX & Structure
- [ ] User goal is clear within 3 seconds
- [ ] Primary action visible and reachable (thumb zone)
- [ ] Navigation is intuitive
- [ ] Empty states designed with guidance
- [ ] Error states designed with recovery path
- [ ] Loading states designed (never blank)
- [ ] Success states designed with positive feedback

### Visual Design
- [ ] 60/30/10 color rule applied
- [ ] 8-point grid spacing applied
- [ ] Max 4 font sizes, 2 weights
- [ ] Visual hierarchy clear at a glance
- [ ] Shadows are soft and tinted
- [ ] Border radius consistent within groups

### Accessibility
- [ ] Contrast ratio meets WCAG 2.1 AA
- [ ] Color is not the only information channel
- [ ] Tap targets >= 44x44pt
- [ ] Screen reader labels present
- [ ] `prefers-reduced-motion` respected
- [ ] Dynamic type scaling supported

### Interaction
- [ ] All interactive elements have states
- [ ] Transitions smooth (150-300ms)
- [ ] Loading indicators for async ops
- [ ] Haptic feedback for key actions
- [ ] Gesture support where appropriate

### Polish
- [ ] No orphaned words
- [ ] Consistent icon style
- [ ] Consistent terminology
- [ ] No placeholder text as labels
- [ ] Proper number/date formatting
- [ ] Dates and times localized

---

*Mobile App UI/UX Design Skill v2.0*
*Framework: 7 Pillars of UX (Morville) + 5 Must-Have UI Skills*
*Last updated: 2026*
