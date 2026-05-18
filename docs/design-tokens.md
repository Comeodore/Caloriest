# Caloriest Design Tokens — extracted from Claude Design references

> Extracted on 2026-05-18. Source: `docs/design-handoff/` (local committed bundle).
> Files read in order: `HANDOFF.md`, `PROTOTYPE_SPEC.md`, `source/colors_and_type.css`,
> `source/palette-wellness.css`, `source/components/Primitives.jsx`,
> `source/components/Chrome.jsx`, `source/screens/AnalyticsScreen.jsx`,
> `source/screens/OnboardingScreen.jsx`, `source/screens/AddFoodSheet.jsx`,
> `source/screens/ProfileScreen.jsx`, `source/screens/DishConstructorScreen.jsx`,
> `source/App.jsx`, `source/data.js`.
>
> There are TWO CSS layers. `colors_and_type.css` is the primary app palette.
> `palette-wellness.css` is a committed override that the prototype loads second —
> it replaces every macro accent with the muted wellness palette (Penna Blue /
> Hudson / Farmer's Market Green) and adds the `--accent-calories`,
> `--ring-tint-*` tokens that the MorphingRing consumes. The production SwiftUI
> asset catalog must honour the wellness overrides, not the iOS-system-color
> values from the base CSS.
>
> When the handoff bundle is updated, re-run the design-fetcher agent to
> regenerate this file.

---

## Colors

Two sub-layers: (A) base app tokens from `colors_and_type.css`, (B) wellness
overrides from `palette-wellness.css`. Overrides win wherever they overlap.

### Surfaces

| Token | Hex / value (light) | Hex / value (dark) | Usage |
|---|---|---|---|
| `bg.base` | `#f5f4f7` (wellness) / `#F2F2F7` (base) | `#181819` (wellness) / `#000000` (base) | Page-level background, `--bg-base`. Wellness override is active. |
| `bg.elevated` | `rgba(255,255,255,0.72)` | `rgba(46,46,49,0.62)` | Primary Liquid Glass surface: cards, sheet body, nav bar. `--bg-elevated`. |
| `bg.overlay` | `rgba(255,255,255,0.55)` | `rgba(58,58,62,0.50)` | Nested / deeper glass overlay. `--bg-overlay`. |
| `bg.tint` | `rgba(31,31,31,0.05)` | `rgba(255,255,255,0.07)` | iOS native fill (search field bg, pill row bgs). `--bg-tint`. |
| `bg.tintStrong` | `rgba(31,31,31,0.10)` | `rgba(255,255,255,0.12)` | Pressed-state fill, active pill bg. `--bg-tint-strong`. |

Source: `palette-wellness.css:9-15`, `palette-wellness.css:49-55`.

### Text

| Token | Light | Dark | Usage |
|---|---|---|---|
| `text.primary` | `#1f1f1f` | `#f5f4f7` | All primary labels. `--text-primary`. |
| `text.secondary` | `#6b6b70` | `#c9c8ce` | Metadata, subtitles, unit labels. `--text-secondary`. |
| `text.tertiary` | `rgba(31,31,31,0.42)` | `rgba(245,244,247,0.50)` | Chevrons, placeholders, disabled states. `--text-tertiary`. |
| `text.onAccent` | `#ffffff` | `#ffffff` | Text on any filled accent button. `--text-on-accent`. |
| `text.link` | `#6b7a92` | `#b9c7e0` | Nav buttons, Cancel/Done, links. `--text-link`. Wellness override replaces #007AFF. |

Source: `palette-wellness.css:17-22`, `palette-wellness.css:57-62`.

### Accents (wellness palette — active overrides)

| Token | Light | Dark | Usage |
|---|---|---|---|
| `accent.calories` | `#b08a5a` (muted amber) | `#cda87a` | Calories ring fill, kcal-only collapsed ring. `--accent-calories`. |
| `accent.protein` | `#6f8bbf` (bright Penna Blue) | `#a8c0e8` | Protein ring fill, protein dot on macro detail row. `--accent-protein`. |
| `accent.fat` | `#d04f8d` (vivid magenta) | `#e87aaf` | Fat ring fill, fat dot on macro detail row. `--accent-fat`. |
| `accent.carbs` | `#8f917c` (Farmer's Market Green) | `#a8aa90` | Carbs ring fill, carbs dot on macro detail row, toast checkmark. `--accent-carbs`. |
| `accent.system` | `#6b7a92` (Penna Blue) | `#b9c7e0` | Primary CTAs, active tab icon, scan tint, search button. `--accent-system`. |
| `accent.cta` | `#6b7a92` | `#5e6f8c` | CTA button fill specifically (same as `accent.system` in light; deeper in dark). `--accent-cta`. |
| `accent.warn` | `#b08a5a` | `#cda87a` | Quick-add chip tint, warnings, over-budget bar. `--accent-warn`. |

Source: `palette-wellness.css:23-29`, `palette-wellness.css:63-68`, `palette-wellness.css:79-100`.

### Ring track tints (Liquid Glass ring backgrounds)

| Token | Light | Dark | Usage |
|---|---|---|---|
| `ring.tintCalories` | `rgba(31,31,31,0.07)` | `rgba(245,244,247,0.10)` | Track behind the calories ring arc. `--ring-tint-calories`. |
| `ring.tintProtein` | `rgba(31,31,31,0.07)` | `rgba(245,244,247,0.10)` | Track behind protein ring arc. `--ring-tint-protein`. |
| `ring.tintFat` | `rgba(31,31,31,0.07)` | `rgba(245,244,247,0.10)` | Track behind fat ring arc. `--ring-tint-fat`. |
| `ring.tintCarbs` | `rgba(31,31,31,0.07)` | `rgba(245,244,247,0.10)` | Track behind carbs ring arc. `--ring-tint-carbs`. |

Source: `palette-wellness.css:86-99`.

### Onboarding-scoped tokens (`--onb-*`)

These are layered only within `OnboardingScreen`. They do not affect the main
app chrome. In SwiftUI, implement as a separate set of constants consumed only
by onboarding views.

| Token | Light | Dark | Usage |
|---|---|---|---|
| `onb.bg` | `#f5f4f7` | `#181819` | Onboarding full-screen background. |
| `onb.elevated` | `rgba(255,255,255,0.78)` | `rgba(46,46,49,0.66)` | Bento card background. |
| `onb.tint` | `rgba(31,31,31,0.05)` | `rgba(255,255,255,0.07)` | Row focus bg, progress strip unfilled. |
| `onb.tintStrong` | `rgba(31,31,31,0.10)` | `rgba(255,255,255,0.12)` | Pace stops (inactive), grabber pill. |
| `onb.text` | `#1f1f1f` | `#f5f4f7` | Primary onboarding text. |
| `onb.textSec` | `#6b6b70` | `#c9c8ce` | Section labels, help text. |
| `onb.textTer` | `rgba(31,31,31,0.42)` | `rgba(245,244,247,0.50)` | Multiplier labels (idle), placeholder text. |
| `onb.accent` | `#6b7a92` (Penna Blue) | `#7B9CFF` | Active radio, progress fill, pace fill, picker Done. |
| `onb.cta` | `#6b7a92` | `#6B89F0` | CTA button fill. |
| `onb.positive` | `#34A853` | `#4ec56a` | Username "Available" pill (fresher green). |
| `onb.negative` | `#c4503a` | `#d97564` | Username "Taken" / "Invalid" pill. |
| `onb.warn` | `#b08a5a` | `#cda87a` | Username "Too short" pill. |
| `onb.separator` | `rgba(31,31,31,0.22)` | `rgba(255,255,255,0.22)` | Bento row dividers — intentionally stronger than app default. |

Source: `source/screens/OnboardingScreen.jsx:31-71`.

### Borders, separators, glass recipes

| Token | Light | Dark | Usage |
|---|---|---|---|
| `border.glass` | `rgba(255,255,255,0.55)` | `rgba(255,255,255,0.12)` | Top-left inset border of every glass surface. |
| `border.glassDark` | `rgba(31,31,31,0.04)` | `rgba(0,0,0,0.30)` | Bottom-right inset border. |
| `separator` | `rgba(31,31,31,0.10)` | `rgba(255,255,255,0.10)` | Hairline between list rows. `--separator`. Wellness override quieter than base. |
| `filter.glass` | `blur(40px) saturate(180%)` | (same) | Standard glass backdrop. `--filter-glass`. |
| `filter.glassStrong` | `blur(60px) saturate(200%)` | (same) | Sheet body (92 % sheet). `--filter-glass-strong`. |
| `shadow.float` | `0 6px 18px rgba(31,31,31,0.05)` | — | Wellness-override card shadow (very soft). |
| `shadow.glass` | `inset 1px 1px 0 var(--border-glass), inset -1px -1px 0 var(--border-glass-dark)` | (adapts via vars) | Every glass surface. |

Source: `palette-wellness.css:32-39`, `colors_and_type.css:39-52`.

### Scenery (ambient page wash)

| Theme | Value |
|---|---|
| Light | Three radial gradients: Penna Blue `rgba(185,199,224,0.45)` at 12%/16%, Hudson `rgba(235,219,211,0.55)` at 88%/80%, Farmer's Green `rgba(143,145,124,0.18)` at 50%/50%. |
| Dark | Two radial gradients: cool blue-grey at 12%/16% opacity 0.35, warm terracotta at 88%/80% opacity 0.30. |

Source: `palette-wellness.css:41-45`, `palette-wellness.css:72-74`.

---

## Gradients

Non-flat backgrounds that can't be expressed as a single asset-catalog color.
Authored as Swift `some View` factories in
`Caloriest/DesignSystem/Gradients.swift` — the §10.7 carve-out permits the
design system to use inline `Color(.sRGB, ...)`; every other module must
read through `AppColor` / `AppGradient`.

### `AppGradient.scenery`

The ambient page-wash that lives behind every screen.

| Source | Path | Lines |
|---|---|---|
| CSS (light) | `docs/design-handoff/source/palette-wellness.css` | 42-45 |
| CSS (dark) | `docs/design-handoff/source/palette-wellness.css` | 72-74 |
| JSX placement | `docs/design-handoff/source/App.jsx` | 158-167 |

**Light mode — 3 stops** (z-order, back to front):

| # | Color (sRGB) | Alpha | Center (% of host) | Ellipse (rx × ry, pt) | Falloff |
|---|---|---|---|---|---|
| 1 | `#b9c7e0` Penna Blue lavender | 0.45 | 12 %, 16 % | 720 × 480 | 60 % |
| 2 | `#ebdbd3` Hudson peach | 0.55 | 88 %, 80 % | 560 × 460 | 60 % |
| 3 | `#8f917c` Farmer's Green | 0.18 | 50 %, 50 % | 560 × 460 | 65 % |

**Dark mode — 2 stops** (no centre green wash):

| # | Color (sRGB) | Alpha | Center (% of host) | Ellipse (rx × ry, pt) | Falloff |
|---|---|---|---|---|---|
| 1 | `rgb(80, 100, 130)` cool blue | 0.35 | 12 %, 16 % | 720 × 480 | 60 % |
| 2 | `rgb(130, 110, 95)` warm brown | 0.30 | 88 %, 80 % | 560 × 460 | 60 % |

**SwiftUI implementation.** `RadialGradient` on iOS 26 is circular —
`startRadius` / `endRadius` are scalars and there is no native elliptical
variant. We approximate the CSS `ellipse <rx> <ry>` by drawing a *circular*
`RadialGradient` of radius `ry × falloff` and then horizontally scaling the
layer by `rx / ry` with `.scaleEffect(x:y:anchor:)`. The `endRadius = ry × falloff`
literally honors the CSS `transparent N%` percentage. Each stop is laid
down as its own `RadialGradient` inside a `ZStack`, mirroring how CSS stacks
multi-radial backgrounds.

**Application scope.** Applied once at `RootView`'s outermost `ZStack`
(opaque `AppColor.Bg.base` underneath, gradient on top, routed content
above). Mirrors the App.jsx contract — backs every screen in the
signed-out flow (Welcome), every onboarding step, the signed-in
placeholder, and (post-v1) the Diary + Profile tabs. Downstream views do
NOT re-fill the base or re-add the gradient; their translucent cards
compose directly on top.

The view is `.allowsHitTesting(false)` — purely decorative; never
intercepts taps. It's sized by an outer `GeometryReader` so the centre
percentages remain screen-relative, with `.ignoresSafeArea()` so the wash
bleeds under the home indicator and the dynamic-island region.

---

## Typography

Base families (all system-native — no web font loading):
- `--font-display`: `"SF Pro Display"`, -apple-system fallback
- `--font-text`: `"SF Pro Text"`, -apple-system fallback
- `--font-rounded`: `"SF Pro Rounded"`, SF Pro Display fallback
- `--font-mono`: `ui-monospace`, "SF Mono", Menlo, Consolas

Source: `colors_and_type.css:111-114`.

### Type scale

| Token | CSS var | Size (pt) | Family | Weight | Letter spacing | Line height | Usage |
|---|---|---|---|---|---|---|---|
| `display.hero` | `--t-hero` | 48 | SF Pro Rounded | 700 | -1 pt | 1.0 | `HeroMetric` value (generic). `.t-hero`, `.t-metric-hero`. Tabular nums enabled. |
| `display.revealHero` | (inline) | 88 | SF Pro Rounded | 700 | -3 pt | 0.95 | Onboarding Reveal kcal number. |
| `display.largeTitle` | `--t-large-title` | 34 | SF Pro Display | 700 | 0.37 pt | 1.12 | `LargeTitle` component (Profile, section headers), `h1` default. |
| `display.title1` | `--t-title-1` | 28 | SF Pro Display | 700 | 0.36 pt | 1.21 | `h2` / `OnbHead` title (28 pt in onboarding). |
| `display.title2` | `--t-title-2` | 22 | SF Pro Display | 700 | 0.35 pt | 1.27 | Meal section header name (`h3`). |
| `display.title3` | `--t-title-3` | 20 | SF Pro Display | 600 | 0.38 pt | 1.25 | Sub-section heads (`h4`). |
| `display.remainingHero` | (inline) | 36 | SF Pro Rounded | 700 | -0.6 pt | 1.1 | "Remaining" value in HeroCard. |
| `display.dateStrip` | (inline) | 30 | SF Pro Display | 700 | 0.36 pt | 1.1 | Date strip title "Tue, 19 May". |
| `display.dayNumber` | (inline) | 22 | SF Pro Rounded | 500 / 700 | -0.4 pt | — | Day cell number (500 idle, 700 selected). Tabular nums. |
| `body.headline` | `--t-headline` | 17 | SF Pro Text | 600 | -0.43 pt | 1.29 | Emphasis labels, table headers. |
| `body.body` | `--t-body` | 17 | SF Pro Text | 400 | -0.43 pt | 1.29 | Default body text, food row names, inputs. |
| `body.callout` | `--t-callout` | 16 | SF Pro Text | 400 | -0.32 pt | 1.31 | Supporting text, identity card subhead. |
| `body.subhead` | `--t-subhead` | 15 | SF Pro Text | 400 | -0.24 pt | 1.33 | Row detail, help text under username, sub-labels. Color: `text.secondary`. |
| `body.footnote` | `--t-footnote` | 13 | SF Pro Text | 400 | -0.08 pt | 1.38 | Card footnotes, meta chips ("This Week"), `OnbWhy` body. Color: `text.secondary`. |
| `body.caption1` | `--t-caption-1` | 12 | SF Pro Text | 400 | 0 | — | `MacroDetail` "of X g" secondary numeric. Color: `text.secondary`. |
| `body.caption2` | `--t-caption-2` | 11 | SF Pro Text | 500 | 0.06 pt | — | Uppercase section labels, "REMAINING" eyebrow, "PROTEIN" macro label. `text-transform: uppercase`. Color: `text.secondary`. |
| `numeric.metric` | (inline) | 24 | SF Pro Rounded | 700 | -0.6 pt | 1.0 | Chart aggregate (weekly avg, latest weight). Tabular nums. |
| `numeric.macroValue` | (inline) | 17 | SF Pro Rounded | 700 | -0.4 pt | 1.1 | `MacroDetail` current grams. Tabular nums. |
| `numeric.quickAddHero` | (inline) | 56 | SF Pro Rounded | 700 | -1.6 pt | 1.0 | Quick Add kcal big input. Tabular nums. |
| `numeric.numericRow` | (inline) | 44 | SF Pro Rounded | 700 | -0.9 pt | 1.0 | Onboarding numeric row (height, weight, target). Tabular nums. |
| `numeric.paceHero` | (inline) | 28 | SF Pro Rounded | 700 | -0.5 pt | — | Onboarding pace kg/week value. |
| `mono.stepCounter` | (inline) | 11 | SF Mono | 400-600 | 0.12 em | — | "Step 1 of 6" in `OnbHeader`. Uppercase, tabular nums. |

Source: `colors_and_type.css:131-203`, `source/screens/AnalyticsScreen.jsx`, `source/screens/OnboardingScreen.jsx`.

---

## Spacing Scale

Base unit: **4 pt** (`--s-1 = 4px`).

| Token | CSS var | Value |
|---|---|---|
| `space.1` | `--s-1` | 4 pt |
| `space.2` | `--s-2` | 8 pt |
| `space.3` | `--s-3` | 12 pt |
| `space.4` | `--s-4` | 16 pt |
| `space.5` | `--s-5` | 20 pt |
| `space.6` | `--s-6` | 24 pt |
| `space.8` | `--s-8` | 32 pt |
| `space.12` | `--s-12` | 48 pt |
| `space.16` | `--s-16` | 64 pt |

Horizontal safe margin: `--safe-x = 16 pt` (applied as leading/trailing padding on all main-scroll content).

Source: `colors_and_type.css:207-217`.

**Observed usage:**
- Screen horizontal padding: 16 pt (`--safe-x`)
- Onboarding horizontal padding: 20 pt (slightly wider for hero-copy breathing room)
- Card internal padding: 16 pt (standard), 20 pt (HeroCard, DishConstructorScreen hero)
- Meal section vertical gap above each section: 20 pt
- Section header bottom padding before card: 8 pt
- List row min-height: 44 pt (touch target)
- Between progress strip segments: 4 pt gap

---

## Corner Radii

| Token | CSS var | Value | Usage |
|---|---|---|---|
| `radius.input` | `--r-input` | 10 pt | Text field wrapper, search field container in AddFoodSheet. |
| `radius.card` | `--r-card` | 20 pt | `GlassCard`, `BentoTile`, `OnbBento` — all primary cards. |
| `radius.sheet` | `--r-sheet` | 28 pt | Bottom sheet top corners, year picker sheet. |
| `radius.pill` | `--r-pill` | 999 pt | Buttons (primary CTA, back button), tag pills, toast, toggle thumb. |
| `radius.listGroup` | (inline) | 14 pt | `ListGroup` GlassCard wrapper. |
| `radius.segmentedThumb` | (inline) | 7 pt | Segmented control thumb. |
| `radius.segmentedContainer` | (inline) | 9 pt | Segmented control outer track. |
| `radius.leadingIcon` | (inline) | 7 pt | ListRow leading icon tile (28x28). |
| `radius.toggle` | (inline) | 999 pt | iOS switch track + thumb. |
| `radius.goalIcon` | (inline) | 12 pt | Goal card icon tile (40x40). |
| `radius.actionChip` | (inline) | 14 pt | Scan / Quick action chips in AddFoodSheet. |
| `radius.foodThumb` | (inline) | 9 pt | Food thumbnail in FoodRow (36x36 default). |
| `radius.avatar` | (inline) | 999 pt | Profile avatar circle (64x64). |
| `radius.weekNavContainer` | (inline) | 20 pt | WeekNav BentoTile (same as `radius.card`). |
| `radius.wheelSelection` | (inline) | 12 pt | Year picker center selection band. |
| `radius.macroBar` | (inline) | 999 pt | MacroDetail progress bar track and fill. |
| `radius.paceSliderThumb` | (inline) | 999 pt | Pace step slider thumb (26x26 white). |

Source: `colors_and_type.css:211-214`, various inline styles throughout JSX.

---

## Motion Specs / Named Animation Curves

### Keyframes (defined globally)

| Keyframe name | Definition | SwiftUI equivalent |
|---|---|---|
| `onb-fwd` | `translateX(24px to 0)` | `.transition(.move(edge: .trailing))` reversed, or custom `AnyTransition` |
| `onb-bwd` | `translateX(-24px to 0)` | `.transition(.move(edge: .leading))` reversed |
| `onb-rise` | `translateY(4px to 0), opacity(0.92 to 1)` | `.transition(.move(edge: .bottom).combined(with: .opacity))` |
| `onb-pop` | `scale(0.7 to 1.06 to 1)` | `.spring(response:0.42, dampingFraction:0.52)` overshoot on `.scaleEffect` |
| `onb-pulse` | `opacity(0.55 to 1), scale(1 to 1.12), infinite` | `.repeatForever(autoreverses:true)` with `.easeInOut(duration:1.1)` |
| `onb-fade-up` | `opacity(0.4 to 1), translateY(8px to 0)` | `.transition(.opacity.combined(with: .move(edge: .bottom)))` |
| `onb-sheet-in` | `translateY(20px to 0), opacity(0.6 to 1)` | `.transition(.move(edge: .bottom).combined(with: .opacity))` |
| `onb-sheet-out` | `translateY(0 to 24px), opacity(1 to 0)` | same transition, removed |
| `onb-backdrop-in` | `opacity(0.5 to 1)` | `.transition(.opacity)` |
| `onb-backdrop-out` | `opacity(1 to 0)` | `.transition(.opacity)` |
| `cal-fade-in` | `opacity(0 to 1), translateY(8px to 0)` | `.transition(.opacity.combined(with: .move(edge: .bottom)))` |
| `cal-sheet-up` | `translateY(100% to 0)` | `.transition(.move(edge: .bottom))` |
| `cal-sheet-down` | `translateY(0 to 100%)` | `.transition(.move(edge: .bottom))`, removed |
| `cal-toast-in` | `opacity(0 to 1), translateY(12px to 0), scale(0.96 to 1)` | `.transition(.scale.combined(with: .opacity))` |
| `scan-sweep` | `top: 6% to 94% to 6%`, infinite | No SwiftUI equivalent needed (replaced by real VisionKit scanner). |
| `wknav-slide-fwd` | `opacity(0 to 1), translateX(14px to 0)` | `.transition(.asymmetric(insertion: .move(edge:.trailing).combined(with:.opacity), removal:.identity))` |
| `wknav-slide-bwd` | `opacity(0 to 1), translateX(-14px to 0)` | Same, reversed direction. |

Source: `source/screens/OnboardingScreen.jsx:96-138`, `source/components/Primitives.jsx:330-338`, `source/screens/AnalyticsScreen.jsx:243-252`.

### Easing functions

| CSS cubic-bezier | Character | SwiftUI mapping | Used for |
|---|---|---|---|
| `cubic-bezier(0.32, 0.72, 0, 1)` | Fast-in, ease-out (Apple's default interactive spring feel) | `.spring(response: 0.36, dampingFraction: 0.72)` = **`AppMotion.pressy`** | Onboarding step transitions (360ms), sheet up/down (260-280ms), toast (280ms), pace slider fill (320ms), status pill (280ms), week nav slide (320ms), back button press (140ms scale). |
| `cubic-bezier(0.34, 1.56, 0.64, 1)` | Overshoot spring | `.spring(response: 0.54, dampingFraction: 0.64)` | Ring `stroke-dashoffset` (540ms), macro bar fill (540ms), CompactMacroRing dashoffset (600ms). |
| `cubic-bezier(0.4, 0, 0.2, 1)` | Smooth ease (Material-style) | `.smooth(duration: 0.36)` = **`AppMotion.snappy`** | Progress strip fill (360ms), calendar disclosure expand (360ms), meal section expand (360ms), macro detail panel expand (360ms), ring `r` and `stroke-width` (420ms), chevron rotate (280ms). |
| `ease` (built-in) | Simple ease | `.easeInOut(duration: X)` | Year wheel item transitions (160ms), toggle (200ms), segmented control thumb (220ms), focus tint on numeric rows (220ms), backdrop (220ms). |
| `ease-in-out` (built-in) | Symmetric ease | `.easeInOut` | Scanner sweep (1500ms, not used in SwiftUI). |

**CLAUDE.md §10.4 token mapping:**
- `AppMotion.pressy` = `.spring(response: 0.32, dampingFraction: 0.72)` — press interactions.
- `AppMotion.transition` = `.snappy(duration: 0.25)` — screen transitions.
- `AppMotion.snappy` = `.snappy(duration: 0.35)` — macro detail row slide-in.

Source: `PROTOTYPE_SPEC.md §1`, `source/screens/OnboardingScreen.jsx:219`, `source/screens/AnalyticsScreen.jsx:456-459`.

---

## Component Primitives

### GlassCard (canonical container)

- Radius: 20 pt (`--r-card`)
- Default padding: 16 pt
- Background: `var(--bg-elevated)` (translucent)
- Backdrop filter: `blur(40px) saturate(180%)`
- Box shadow: `inset 1px 1px 0 var(--border-glass), inset -1px -1px 0 var(--border-glass-dark)`
- Text color: `text.primary`
- Do NOT add drop shadows (CLAUDE.md §10.8)

Source: `source/components/Primitives.jsx:7-26`.

### BentoTile (same as GlassCard, used inside AnalyticsScreen)

Structurally identical to `GlassCard`. Used for `WeekNav`, `HeroCard`, `MealSection` body, `WeeklyBarChart`, `WeightLineChart`, `WellbeingCard`. Default padding 16 pt.

Source: `source/screens/AnalyticsScreen.jsx:138-156`.

### OnbBento (onboarding-scoped card)

- Radius: 20 pt
- Background: `var(--onb-elevated)`
- Backdrop filter: `blur(40px) saturate(180%)`
- Box shadow: `inset 1px 1px 0 var(--onb-border), inset -1px -1px 0 var(--onb-border-dark)`
- Text color: `onb.text`

Source: `source/screens/OnboardingScreen.jsx:321-334`.

### Button

| Variant | Background | Text color | Notes |
|---|---|---|---|
| `primary` | `var(--accent-system)` = `#6b7a92` | `#FFFFFF` | CTAs, confirm actions. |
| `secondary` | `rgba(0,122,255,0.16)` | `var(--text-link)` | Note: uses hardcoded rgba; in SwiftUI use `accent.system.opacity(0.16)`. |
| `tertiary` | `var(--bg-elevated)`, glass | `text.primary` | Ghost button with glass fill. |
| `destructive` | `var(--accent-protein)` = `#6f8bbf` (wellness) | `#FFFFFF` | Delete confirm. Note: `--accent-protein` is Penna Blue in wellness palette, not red. Red `#FF3B30` appears only as a direct color on the Sign Out row in ProfileScreen (outside this component). |

Sizes:
- `small`: 32 pt height, 14 pt H-padding, font 15 pt
- `regular`: 44 pt height, 20 pt H-padding, font 17 pt
- `large`: 56 pt height, 24 pt H-padding, font 17 pt (Note: `OnbCta` uses 52 pt height)

- Corner radius: 999 pt (pill)
- Font: SF Pro Text, weight 600, letter-spacing -0.43 pt
- Pressed state: `scale(0.97)`, `opacity 0.7` — 120ms ease
- Disabled: `opacity 0.4`
- Icon size: 19 pt (regular/large), 16 pt (small)

Source: `source/components/Primitives.jsx:31-82`.

### OnbCta (onboarding bottom-pinned CTA)

- Height: 52 pt, width: 100%, corner radius 999 pt
- Background: `var(--onb-cta)` = `#6b7a92` (light) / `#6B89F0` (dark)
- Text: SF Pro Text 17 pt, weight 600, `#fff`
- Pressed: `scale(0.98)`, `opacity 0.85` — 140ms ease
- Disabled: `opacity 0.45`, `cursor: not-allowed`
- Shadow: `0 10px 20px rgba(107,122,146,0.18)` (light only, none when disabled)
- Padding: `6px 20px 18px` wrapper div (accounts for home indicator)

Source: `source/screens/OnboardingScreen.jsx:357-383`.

### Welcome CTA (Continue with Google)

- Height: 56 pt, corner radius 999 pt
- Background: `var(--onb-elevated)` glass (NOT a filled primary button)
- Leading icon: 22x22 circle with `onb.tintStrong` bg, text "G" (placeholder for Google logo)
- Font: SF Pro Text 17 pt, weight 600, color `onb.text`
- No pressed scale animation defined; standard focus ring only

Source: `source/screens/OnboardingScreen.jsx:429-452`.

### SearchInput (display-only, from Primitives)

- Height: 36 pt, corner radius 10 pt
- Background: `bg.tint` (idle) / `bg.tintStrong` (focused)
- Font: SF Pro Text 17 pt, letter-spacing -0.43 pt
- Leading icon: `magnifyingglass` SF Symbol, 17 pt, `text.secondary`
- Placeholder color: `text.secondary`; typed value color: `text.primary`

Source: `source/components/Primitives.jsx:87-107`.

### AddFoodSheet search field (real input)

- Height: 40 pt, corner radius 12 pt
- Background: `bg.tint`
- Leading icon: `magnifyingglass` 18 pt
- Clear button: `xmark.circle.fill` 17 pt (appears when query non-empty)
- Search button: pill, 13 pt weight 600, `accent.system` bg when query present, `bg.tintStrong` when empty

Source: `source/screens/AddFoodSheet.jsx:57-86`.

### SegmentedControl

- Height: 32 pt, corner radius: 9 pt (outer), 7 pt (thumb)
- Background: `bg.tint`
- Thumb: `bg.elevated` glass, shadow `0 3px 8px rgba(0,0,0,0.12), 0 0 0 0.5px rgba(0,0,0,0.04), inset 1px 1px 0 var(--border-glass)`
- Thumb transition: `translateX(idx * 100%)`, 220ms `cubic-bezier(0.4,0,0.2,1)` = `.smooth(duration:0.22)`
- Label: SF Pro Text 13 pt, weight 600 (selected) / 500 (idle), `text.primary`
- Horizontal padding: 2 pt (container), gap between cells: 0 (grid-based)

Source: `source/components/Primitives.jsx:177-209`.

### OnbSexSeg (3-option variant)

- Height: 34 pt cells, 3-column grid, corner radius 12 pt (outer), 9 pt (thumb)
- Margin: `0 12px 8px` (inside bento)
- Thumb transition: 280ms `cubic-bezier(0.32, 0.72, 0, 1)` (faster/springier than app segmented)
- Label: 13.5 pt, weight 600 (selected) / 500 (idle), color transitions `onb.text` / `onb.textSec` in 220ms ease

Source: `source/screens/OnboardingScreen.jsx:655-692`.

### Toggle (iOS switch)

- Track: 51x31 pt, corner radius 999 pt
- Background: `accent.carbs` (on) / `bg.tintStrong` (off) — 200ms ease
- Thumb: 27x27 pt, white, corner radius 999 pt, shadow `0 2px 4px rgba(0,0,0,0.15), 0 0 0 0.5px rgba(0,0,0,0.04)`
- Thumb `left`: `22 pt` (on) / `2 pt` (off) — 200ms ease

Source: `source/components/Primitives.jsx:285-304`.

### ListRow

- Min-height: 44 pt, padding: `10px 16px`
- Font: SF Pro Text 17 pt, letter-spacing -0.43 pt, `text.primary`
- Detail text: 17 pt, `text.secondary`, tabular nums
- Leading icon tile: 28x28 pt, corner radius 7 pt, `accent.system` bg (default), white icon
- Chevron: `chevron.right` 14 pt, `text.tertiary`
- Separator: 0.5 pt, `separator` color, between items in `ListGroup`

Source: `source/components/Primitives.jsx:245-280`.

### ListGroup

- Radius: 14 pt (GlassCard wrapper)
- Header: SF Pro Text 13 pt, weight 500, letter-spacing 0.5 pt, uppercase, `text.secondary`, padding `0 16px 6px`
- Footer: SF Pro Text 13 pt, `text.secondary`, padding `6px 16px 0`
- Between items: 0.5 pt separator

Source: `source/components/Primitives.jsx:214-240`.

### FoodRow (diary / search result row)

- Padding: `8px 12px`
- Thumbnail: `FoodThumb` 36x36 pt, radius 9 pt, category-tinted icon background
- Name: SF Pro Text 15 pt, weight 600, `text.primary`, single line with ellipsis
- Secondary line: 12 pt, `text.secondary`, tabular nums (`P * F * C` format)
- Trailing kcal: SF Pro Rounded 16 pt, weight 700, `text.primary`, tabular nums
- Trailing "kcal" unit: 10 pt, weight 500, `text.secondary`

Source: `source/components/Chrome.jsx:116-147`.

### MealSection

- Top spacing before each section: 20 pt (`padding: '20px 16px 0'`)
- Section header: outside the BentoTile
  - Meal name: `display.title2` (22 pt, weight 700)
  - Total kcal: SF Pro Rounded 17 pt, weight 700, tabular nums
  - Chevron (when has items): 14 pt `text.secondary`, rotates 0 deg to -90 deg when toggled
- Card body (BentoTile, padding 0):
  - Top row always visible: "N items" / "No food logged." (15 pt, `text.secondary`) + "Add" link (`text.link`, 15 pt, weight 500, plus.circle icon)
  - Content area expand/collapse: `grid-template-rows 0fr to 1fr` 360ms `.smooth`, inner `opacity 240ms ease 80ms delay`, inner `translateY -4px to 0` 320ms `.smooth` 60ms delay
  - Add icon: `plus.circle` SF Symbol 17 pt

Source: `source/screens/AnalyticsScreen.jsx:836-937`.

### HeroCard

- BentoTile, padding 20 pt
- Details toggle button: top-right absolute, `bg.tint`/`bg.tintStrong`, corner radius 999 pt, padding `6px 10px 6px 12px`, font 12 pt weight 600, `text.secondary`
- Ring + metric row: flex, gap 18 pt; ring is 128x128 pt SVG; metric column flex-1
- "Remaining" eyebrow: 13 pt, weight 500, uppercase, letter-spacing 0.4 pt, `text.secondary`
- Remaining value: SF Pro Rounded 36 pt, weight 700, letter-spacing -0.6 pt, `text.primary`
- Remaining "kcal" unit: 16 pt, `text.secondary`, weight 500
- "N eaten of N goal" subline: 13 pt, `text.secondary`, tabular nums

Source: `source/screens/AnalyticsScreen.jsx:277-368`.

### MacroDetail (expanded macro row)

- 3-column grid, gap 12 pt, `marginTop 16 pt`, `paddingTop 14 pt`, hairline separator above
- Color dot: 8x8 pt, corner radius 999 pt, macro accent color
- Label: 11 pt, weight 600, uppercase, letter-spacing 0.4 pt, `text.secondary`
- Current value: SF Pro Rounded 17 pt, weight 700, letter-spacing -0.4 pt, `text.primary`
- "of X g" suffix: 12 pt, weight 500, `text.secondary`
- Progress bar: height 4 pt, corner radius 999 pt, `bg.tint` track, macro color fill, `width 540ms cubic-bezier(0.34,1.56,0.64,1)` (spring overshoot)

Source: `source/screens/AnalyticsScreen.jsx:373-414`.

### WeekNav (day strip)

- BentoTile padding 12 pt
- Outer grid: `auto 1fr auto` with 4 pt gap
- Arrow buttons: 32x32 pt, corner radius 999 pt, `bg.tint` background
- DOW header row: 7 cells, 11 pt weight 600, `text.secondary`, letter-spacing 0.4 pt
- Day cell: flex column, gap 3 pt, padding `4px 0 6px`
  - Date number: SF Pro Rounded 22 pt, weight 500 (idle) / 700 (selected), `text.primary` (idle) / `accent.system` (selected)
  - Today dot: 4x4 pt circle, `accent.system` (today) / transparent (other)
- Week slide animation: 320ms `cubic-bezier(0.32,0.72,0,1)`, translateX(14px to 0 or -14px to 0)

Source: `source/screens/AnalyticsScreen.jsx:162-263`.

### OnbHeader (onboarding chrome)

- Absolute, top 54 pt, padding-top 10 pt
- Back button: 38x38 pt, corner radius 999 pt, `onb.elevated` glass, scale `0.92` on press (140ms)
- Step counter: SF Mono 11 pt, letter-spacing 0.12em, uppercase, `onb.textSec`; bold number in `onb.text` weight 600
- Progress strip: 6 segments, height 3 pt, corner radius 999 pt, gap 4 pt, padding `14px 20px 0`; filled = `onb.accent`, unfilled = `onb.tint`; transition 360ms `cubic-bezier(0.4,0,0.2,1)`

Source: `source/screens/OnboardingScreen.jsx:231-290`.

### OnbNumericRow

- Padding: `18px 18px`
- Label: 13 pt, weight 500, letter-spacing 0.04em, uppercase, `onb.textSec`
- Input wrapper: inline-flex, padding `4px 10px`, corner radius 10 pt
  - Background: `onb.tint` when focused, transparent when idle — 220ms ease
- Number input: SF Pro Rounded 44 pt, weight 700, letter-spacing -0.9 pt, tabular nums, caret `onb.accent`
- Unit label: 14 pt, `onb.textSec`, weight 500

Source: `source/screens/OnboardingScreen.jsx:903-958`.

### OnbUsernamePill

- Animated on remount: `onb-fade-up` 280ms `cubic-bezier(0.32,0.72,0,1)`
- Status dot: 8x8 pt, corner radius 999 pt; pulsing animation when `checking`
- Ring glow: `box-shadow: 0 0 0 4px rgba(r,g,b,0.22)` where rgb matches fg color
- Label: 12.5 pt, weight 500, letter-spacing -0.08 pt, `palette.fg`
- Colors by state: `available` = `onb.positive`, `taken`/`invalid` = `onb.negative`, `checking` = `onb.textTer`, `short` = `onb.warn`

Source: `source/screens/OnboardingScreen.jsx:543-575`.

### Sheet (bottom sheet wrapper)

- Height: 92% default (94% for DishConstructor)
- Corner radius: 28 pt top corners only
- Background: `bg.elevated`, backdrop `blur(60px) saturate(200%)` (strong)
- Grab handle: 36x5 pt, corner radius 999 pt, `text.tertiary`, centered top with 6 pt padding
- Backdrop: `rgba(0,0,0,0.25)`, fade-in 200ms ease
- Enter animation: `cal-sheet-up` 280ms `cubic-bezier(0.32,0.72,0,1)`
- Exit animation: `cal-sheet-down` 260ms `cubic-bezier(0.32,0.72,0,1)`
- Exit delay: 260ms before unmount

Source: `source/screens/AddFoodSheet.jsx:433-488`.

### SheetHeader

- Height: 44 pt, padding `0 8px`
- Cancel: SF Pro Text 17 pt, weight 400, `text.link`
- Done: SF Pro Text 17 pt, weight 600, `text.link`
- Title: centered absolutely, SF Pro Text 17 pt, weight 600, letter-spacing -0.43 pt, `text.primary`

Source: `source/screens/AddFoodSheet.jsx:403-427`.

### ActionChip (Scan / Quick in AddFoodSheet)

- GlassCard, radius 14 pt
- Button 100% width, padding `12px 8px`, flex column, gap 6 pt
- Icon container: 36x36 pt, radius 10 pt, `tint20` background, icon 22 pt at full tint
- Label: SF Pro Text 13 pt, weight 500, `text.primary`

Source: `source/screens/AddFoodSheet.jsx:126-147`.

### Toast

- Position: `bottom: 110 pt` (above tab bar), centered, `z-index: 200`
- Background: `rgba(28,28,30,0.92)`, corner radius 999 pt
- Backdrop filter: `blur(20px)`
- Shadow: `0 8px 24px rgba(0,0,0,0.2)`
- Content: `checkmark.circle.fill` 17 pt `accent.carbs` + message text
- Text: 14 pt, weight 600, `#fff`
- Padding: `10px 16px`
- Enter animation: `cal-toast-in` 280ms `cubic-bezier(0.32,0.72,0,1)`
- Duration: 2200ms then removed

Source: `source/App.jsx:194-213`.

### CaloriestTabBar

- Position: `bottom: 38 pt` (accounts for home indicator), `left/right: 12 pt`
- Height: 56 pt, corner radius 28 pt (pill shape)
- Background: `bg.elevated` glass, backdrop `blur(40px) saturate(180%)`
- Shadow: `inset 1px 1px 0 var(--border-glass), inset -1px -1px 0 var(--border-glass-dark), 0 8px 24px rgba(0,0,0,0.08)`
- Grid: 2 equal columns, padding `0 4px`
- Tab item: flex column, gap 2 pt, padding `6px 0`
  - Icon: 24 pt SF Symbol; active = filled variant (`flame.fill`), inactive = outline
  - Label: SF Pro Text 10 pt, weight 500, letter-spacing 0.06 pt
  - Color: `accent.system` (active) / `text.secondary` (idle)

Source: `source/App.jsx:264-295`.

### LargeTitle

- Padding: `6px 16px 8px`
- Font: SF Pro Display 34 pt, weight 700, letter-spacing 0.37 pt, line-height 1.1, `text.primary`

Source: `source/components/Primitives.jsx:309-324`.

### NavBar

- Sticky, `z-index: 10`
- Background: `bg.elevated`, backdrop `blur(40px) saturate(180%)`
- Height: 44 pt, padding `0 8px`
- Inline title: SF Pro Text 17 pt, weight 600, letter-spacing -0.43 pt, `text.primary`, centered absolutely
- NavButton: SF Pro Text 17 pt, weight 400, `text.link`

Source: `source/components/Chrome.jsx:4-45`.

### Profile identity card

- GlassCard, padding 20 pt
- Avatar: 64x64 pt circle, gradient `linear-gradient(135deg, rgba(185,199,224,0.92), rgba(235,219,211,0.92))`
- Initials: SF Pro Display 22 pt, weight 700, letter-spacing -0.4 pt, `text.primary`
- Name: SF Pro Display 20 pt, weight 700, letter-spacing -0.3 pt, `text.primary`
- Username: 14 pt, `text.secondary`, letter-spacing -0.08 pt, margin-top 2 pt

Source: `source/screens/ProfileScreen.jsx:12-34`.

### WellbeingCard

- BentoTile, padding 0 (collapsed) or 16 pt (with state)
- Collapsed header: padding `14px 16px`, icon tile 40x40 pt radius 10 pt `bg.tint`, icon `face.smiling` 22 pt `accent.system`
- Title: 16 pt, weight 600, `text.primary`, letter-spacing -0.32 pt
- Subtitle: 13 pt, `text.secondary`
- State chips: 3-column grid, gap 8 pt, padding `0 12px 14px`; each chip BentoTile-style `bg.tint` radius 12 pt, padding `12px 6px`
- Insight state: `accent.system` icon 28x28 pt circle, "CALORIEST INSIGHT" 10 pt uppercase `accent.system`, tip text 13-14 pt

Source: `source/screens/AnalyticsScreen.jsx:746-831`.

---

## Macro Ring Geometry

The `MorphingRing` in `AnalyticsScreen.jsx` is the primary ring. Measurements below are for `size = 128 pt` (the value used in `HeroCard`).

### Collapsed state (kcal-only single ring)

| Property | Computed value (size=128) | Token name |
|---|---|---|
| Outer SVG size | 128x128 pt | — |
| Center (cx, cy) | 64, 64 | — |
| Outer stroke width (`tCol`) | 22 pt | `ring.stroke.kcalOnly` |
| Outer ring radius | `64 - 22/2 - 2 = 51 pt` | `ring.radius.kcalOuter` |
| Inner rings radius | collapsed toward center (0.62x51, 0.42x51, 0.22x51) — invisible | — |
| Inner ring stroke width | 0 pt (collapsed) | — |
| Center label safe zone | `51 - 22/2 = 40 pt` inner clear radius | Computed: `cx - r0_col - tCol/2` |
| Fill color | `var(--accent-calories)` = `#b08a5a` / `#cda87a` | `accent.calories` |
| Track color | `var(--ring-tint-calories)` | `ring.tintCalories` |

### Expanded state (4 concentric rings)

| Property | Computed value (size=128) | Token name |
|---|---|---|
| Outer SVG size | 128x128 pt | — |
| Per-ring stroke width (`tEx`) | 8 pt | `ring.stroke.expanded` |
| Gap between rings | 3 pt | `ring.gap` |
| Calories ring radius (r0) | `64 - 8/2 - 2 = 58 pt` | — |
| Protein ring radius (r1) | `58 - 8 - 3 = 47 pt` | — |
| Fat ring radius (r2) | `47 - 8 - 3 = 36 pt` | — |
| Carbs ring radius (r3) | `36 - 8 - 3 = 25 pt` | — |
| Inner safe zone (inside Carbs) | `25 - 8/2 = 21 pt` radius | `ring.innerMargin` for center label |
| Calories fill | `var(--accent-calories)` | `accent.calories` |
| Protein fill | `var(--accent-protein)` | `accent.protein` |
| Fat fill | `var(--accent-fat)` | `accent.fat` |
| Carbs fill | `var(--accent-carbs)` | `accent.carbs` |
| All tracks | `var(--ring-tint-*)` = `rgba(31,31,31,0.07)` light | `ring.tint*` |

### Opacity densities

The CLAUDE.md §10.3 spec calls for "P 0.85 / F 0.55 / C 0.30" opacity density for single-hue density coding. The prototype instead uses **distinct hues per macro** (per wellness palette) with `opacity: expanded ? 1 : 0` on non-calories rings. The full-opacity distinct-hue approach is the implemented reference. The CLAUDE.md §10.7 hybrid rule governs:
- **Ring itself**: use the per-macro distinct hues from `palette-wellness.css`. The prototype uses distinct hues — this is the implemented reference.
- **Macro detail row dots**: always use the four named `accent.*` hues (`accent.protein`, `accent.fat`, `accent.carbs`, `accent.calories`).

### Morph animation

Driven by CSS `transition` on SVG attributes (in SwiftUI: use `.matchedGeometryEffect` for the outer ring and `withAnimation` for inner ring appearances):

```
r:                  420ms cubic-bezier(0.4,0,0.2,1)      → .smooth(duration: 0.42)
stroke-width:       420ms cubic-bezier(0.4,0,0.2,1)      → .smooth(duration: 0.42)
stroke-dashoffset:  540ms cubic-bezier(0.34,1.56,0.64,1) → spring overshoot
opacity:            280ms ease                             → .easeInOut(duration: 0.28)
```

Source: `source/screens/AnalyticsScreen.jsx:425-509`.

The `CompactMacroRing` (3-ring P/F/C only, no calories outer) uses `size=128`, `thickness=11`, `ringGap=4`:
- Outer radius: `64 - 11/2 - 2 = 56.5 pt`
- Middle radius: `56.5 - 11 - 4 = 41.5 pt`
- Inner radius: `41.5 - 11 - 4 = 26.5 pt`

Source: `source/screens/AnalyticsScreen.jsx:517-553`.

---

## Screen Anatomies

### 1. Welcome (Onboarding step 01)

- No header chrome, no progress bar.
- Full screen: `onb.bg` background + scenery wash.
- Content area bottom-anchored:
  - Eyebrow: `Caloriest` in `onb.textSec`, SF Mono 11 pt uppercase, with 7x7 pt brand dot (`#8f917c`, `onb-pop` on mount).
  - H1: "Track what you eat. Honestly" — 38 pt, weight 700, letter-spacing -0.8 pt, `onb.text`.
  - Subtitle: 17 pt, `onb.textSec`, letter-spacing -0.24 pt.
- CTA: Welcome glass pill (NOT filled primary) — "Continue with Google".

Source: `source/screens/OnboardingScreen.jsx:397-453`.

### 2. Username (Onboarding step 02)

- `OnbHeader`: back chip + "Step 1 of 6" + 6-segment progress (1 filled).
- `OnbHead`: title "Pick a username", subtitle about sharing meals.
- `OnbBento` card: bare text input (SF Pro Display 22 pt, weight 600) + `OnbUsernamePill` trailing.
- Help text: 12 pt, `onb.textSec`.
- `OnbWhy` privacy note.
- `OnbCta`: disabled until `status === 'available'`.

Constraints: input strips to `[a-z0-9_]`, max 20 chars, lowercased; debounce 380ms.

Source: `source/screens/OnboardingScreen.jsx:459-575`.

### 3. About (Onboarding step 03)

- `OnbHeader`: "Step 2 of 6", 2 segments filled.
- `OnbHead`: title "A little about you".
- `OnbBento` sex card: section label "SEX" (11 pt uppercase) + `OnbSexSeg` (3-option: Male / Female / Other).
- `OnbBento` year card (tappable): label row with "Tap to pick" affordance + chevron; body shows birth year in 48 pt Rounded + "age N" right-aligned.
- `OnbWhy`.
- `OnbCta`.
- Sub-modal `OnbYearWheel`: backdrop + bottom sheet (radius 28 pt), grabber, Cancel/Done header, 5-visible-row scroll wheel, center selection band (radius 12 pt, `onb.tint` bg), top+bottom fade masks.

Source: `source/screens/OnboardingScreen.jsx:580-863`.

### 4. Body (Onboarding step 04)

- `OnbHeader`: "Step 3 of 6", 3 segments filled.
- `OnbHead`: title "Height and current weight".
- `OnbBento` combined card: `OnbNumericRow` Height (cm, min 120, max 220) + hairline separator (0.5 pt `onb.separator`) + `OnbNumericRow` Weight today (kg, min 30, max 220, precision 1).
- `OnbWhy`.
- `OnbCta`.

Source: `source/screens/OnboardingScreen.jsx:868-901`.

### 5. Activity (Onboarding step 05)

- `OnbHeader`: "Step 4 of 6", 4 segments filled.
- `OnbHead`: title "How active is a normal day?"
- `OnbBento` radio list (5 rows, hairline separators):
  - Each row: 22x22 pt radio circle (filled `onb.accent` when selected, white inner dot 8x8 pt) + name (15.5 pt weight 600) + example sentence (12.5 pt `onb.textSec`) + multiplier (12.5 pt SF Pro Rounded tabular).
  - Active state: circle filled, label + multiplier recolor to `onb.accent` — 200-220ms ease.
- `OnbWhy`.
- `OnbCta`.

Source: `source/screens/OnboardingScreen.jsx:964-1030`.

### 6. Goal (Onboarding step 06)

- `OnbHeader`: "Step 5 of 6", 5 segments filled.
- `OnbHead`: title "What are you here for?"
- 3 separate `OnbBento` cards with 10 pt gap:
  - Each card: 40x40 pt icon tile (radius 12 pt) + name (17 pt weight 600) + example sentence (13 pt `onb.textSec`) + chevron trailing.
  - Active: icon tile fills `onb.accent`, title recolors to `onb.accent` — 220ms ease.
  - Icons: `arrow.down` (Lose) / `minus` (Maintain) / `arrow.up` (Gain).
- `OnbCta`.

Routing: tapping Continue when `goal === 'maintain'` skips Pace and goes to Reveal.

Source: `source/screens/OnboardingScreen.jsx:1035-1091`.

### 7. Pace + Target (Onboarding step 07)

- `OnbHeader`: "Step 6 of 6", 6 segments filled.
- `OnbHead`: title "Where to, and how fast?"
- `OnbBento` target weight: `OnbNumericRow` Target weight (kg) + delta chip (right-aligned, 12.5 pt `onb.accent` weight 600, tabular nums).
- `OnbBento` pace slider:
  - Header: "Weekly pace" label (11 pt uppercase) + pace value (SF Pro Rounded 28 pt weight 700, tabular nums) + "kg / week" unit.
  - Track: 3 pt height, radius 999 pt, `onb.tint`; fill: `onb.accent`, `width 320ms cubic-bezier(0.32,0.72,0,1)`.
  - 4 stop dots: 18x18 pt each, filled `onb.accent` up to active, `onb.tintStrong` beyond; scale `1.0` (active) / `0.55` (inactive) — 220ms ease.
  - White thumb: 26x26 pt, corner radius 999 pt, shadow `0 2px 6px rgba(0,0,0,0.18)`, moves `left 320ms cubic-bezier(0.32,0.72,0,1)`.
  - Stop labels: 11 pt tabular, `onb.text` weight 600 (active) / `onb.textSec` weight 400 (idle) — 220ms ease.
  - Summary chip: `borderRadius 12 pt`, `onb.tint` bg, 13 pt, shows "About N weeks at this pace / ~+/-N kcal/day".
- `OnbCta`.

Source: `source/screens/OnboardingScreen.jsx:1096-1215`.

### 8. Reveal (Onboarding step 08)

- No header, no progress bar.
- Full-screen vertically centered content:
  - Eyebrow: "YOUR DAILY TARGET" 11 pt, weight 600, letter-spacing 0.10em, uppercase, `onb.textSec`.
  - Hero number: SF Pro Rounded 88 pt, weight 700, letter-spacing -3 pt, `onb.text`, `onb-rise` animation (540ms).
  - "kcal" unit: 22 pt, weight 500, `onb.textSec`.
  - Sub-line: 15 pt, `onb.textSec`; goal phrase bolded in `onb.text`.
  - Formula chip: `borderRadius 16 pt`, `onb.tint` bg, 13 pt, with formula-icon "f" in 26x26 circle.
  - Macro line: "Protein Ng / Fat Ng / Carbs Ng" in 13 pt, values bolded in `onb.text`.
- `OnbCta` "Start tracking".

Source: `source/screens/OnboardingScreen.jsx:1220-1291`.

### 9. Diary / Calories tab (AnalyticsScreen)

- **Top-bar:** no separate NavBar component. `paddingTop: 54 pt` from scroll host. Date title inline.
- **Date title row** (tappable): SF Pro Display 30 pt, weight 700, letter-spacing 0.36 pt, `text.primary`; trailing 28x28 pt chevron pill (`bg.tint`/`bg.tintStrong`, rotates 180 deg when open — 280ms smooth).
- **Week strip disclosure** (collapsed by default): `grid-template-rows 0fr to 1fr` 360ms smooth; inner opacity 220ms/60ms delay; inner translateY -6px to 0 280ms/40ms delay.
  - `WeekNav` inside: BentoTile, DOW header, 7 day cells, prev/next arrow buttons. Day selection: bolder weight + `accent.system` color only. Today dot: 4 pt `accent.system` circle.
- **HeroCard**: padded `4px 16px 0`. See HeroCard primitive above.
- **Meal sections** (x4: Breakfast / Lunch / Dinner / Snacks): padded `20px 16px 0`. See MealSection primitive above.
- **Tab bar** at bottom (see CaloriestTabBar primitive).
- **Loading/empty state**: no spinner (offline-first, CLAUDE.md §10.5). Empty meal shows "No food logged."
- **No floating FAB.** Add is always via in-meal "Add" affordance.

Note: WeeklyBarChart, WeightLineChart, and WellbeingCard exist in the prototype source but HANDOFF.md §6.0 defers these to v1.1. They are documented here for completeness but must not be shipped in v1.

Source: `source/screens/AnalyticsScreen.jsx:6-133`.

### 10. Profile tab (ProfileScreen)

- `LargeTitle` "Profile" (34 pt, SF Pro Display, weight 700).
- `GlassCard` identity card: avatar (64 pt circle, gradient initials) + name (SF Pro Display 20 pt, weight 700) + username (14 pt, `text.secondary`). Padding: `4px 16px 16px`.
- `ListGroup` "Appearance": `SegmentedControl` Light/Dark inside, padding `12px 16px`.
- `ListGroup` (no header): Sign out row — 17 pt, weight 600, `#FF3B30` (hard-coded iOS-system red), centered text. Press: `opacity 0.6` 140ms ease.

Note: Sign Out uses `#FF3B30` — the iOS-system red from the BASE `colors_and_type.css`. This is correct for a destructive action indicator and is NOT the wellness `--accent-protein`.

Source: `source/screens/ProfileScreen.jsx`.

### 11. Add Food sheet (AddFoodSheet)

- `Sheet` wrapper: 92% height, backdrop, grab handle.
- `SheetHeader`: Cancel (weight 400) / "Add to {Meal}" / Done (weight 600), all `text.link`.
- Search row (40 pt, radius 12 pt, `bg.tint`): magnifyingglass icon + text input + clear x + Search pill button.
- Action chips row: 2-column grid (Scan, Quick), each a GlassCard 14 pt radius.
- Segmented control (Library / Recent / Favorites).
- Results: `GlassCard` with `FoodRow` list. During search: `SearchingPlaceholder` (skeleton rows at 0.5 opacity). No results: centered 15 pt message.
- **Scan mode** (`ScannerView`): full-bleed black. Back pill + title "Scan Barcode" + flash button at top. Viewfinder frame 270x160 pt with corner brackets (26x26 pt, 3 pt border, 8 pt radius). Scanning line sweep animation. Detected card bottom-anchored at `bottom: 110 pt`.
- **Quick Add mode** (`QuickAddView`): Back / "Quick Add" / Save header. Hero kcal GlassCard (20 pt padding) with +/-10 stepper buttons (44x44 pt, `bg.tint`) + 56 pt SF Pro Rounded input. Macro rows section (GlassCard). Name input section (GlassCard). Primary CTA "Add to {Meal}".

Source: `source/screens/AddFoodSheet.jsx`.

### 12. Dish Constructor (DishConstructorScreen)

- `Sheet` 94% height.
- `NavBar`: Cancel (leading) / "New Dish" (title) / Save (trailing, `text.link`).
- Hero GlassCard: gradient tint bg, "Cooked Density" eyebrow, large kcal/100g value (SF Pro Rounded 52 pt), KeyVal row (Total kcal / Raw g / Cooked g / Yield %).
- Section 1 "Ingredients (Raw State)": numbered `SectionHeader` + GlassCard ingredient table.
- Section 2 "Cooking loss": slider.
- Section 3 "Density": `DensityVisual` SVG bars.
- Save CTA.

**v1 note:** This screen is deferred to v1.1 (CLAUDE.md §6.0 / §15). Source documented here for reference only.

Source: `source/screens/DishConstructorScreen.jsx`.

---

## Animation Spec

One row per user-perceivable transition. All haptics are native spec (web prototype is silent).

| # | Trigger | Element | Type | Duration | Curve / Spring params | Direction | Haptic |
|---|---|---|---|---|---|---|---|
| 1 | App theme switch | All `var(--)` consumers | CSS variable swap | instant | — | bidirectional | `.selection` (light) |
| 2 | Tab bar press | Tab icon color | CSS `color` transition | 200ms | ease | bidirectional | `.selection` |
| 3 | Toast appear | Bottom pill | `cal-toast-in` (translateY 12px to 0 + scale 0.96 to 1 + opacity) | 280ms | `cubic-bezier(0.32,0.72,0,1)` = `AppMotion.pressy` | up-in | `.notificationSuccess` |
| 4 | Toast auto-dismiss | Toast pill | opacity fade-out | 200ms (after 2200ms hold) | ease | out | none |
| 5 | Onboarding next step | Step container | `onb-fwd` (translateX 24px to 0 + opacity) | 360ms | `cubic-bezier(0.32,0.72,0,1)` = `AppMotion.pressy` | left to right | `.selection` |
| 6 | Onboarding back step | Step container | `onb-bwd` (translateX -24px to 0) | 360ms | `cubic-bezier(0.32,0.72,0,1)` = `AppMotion.pressy` | right to left | `.selection` |
| 7 | Progress strip advance | Segment background | `background` transition | 360ms | `cubic-bezier(0.4,0,0.2,1)` = `.smooth` | left-to-right | none |
| 8 | Back button press | Button scale | `transform: scale(0.92)` | 140ms | ease | bidirectional | `.impactLight` |
| 9 | Welcome brand dot mount | Dot | `onb-pop` (scale 0.7 to 1.06 to 1) | 420ms | `cubic-bezier(0.32,0.72,0,1)` | in (on mount) | none |
| 10 | Username status change | `OnbUsernamePill` remount | `onb-fade-up` (translateY 8px to 0, opacity 0.4 to 1) | 280ms | `cubic-bezier(0.32,0.72,0,1)` | up-in | `.selection` on change; `.notificationWarning` for taken/invalid; `.notificationSuccess` once on available |
| 11 | Username checking state | Status dot | `onb-pulse` (opacity 0.55 to 1, scale 1 to 1.12) | 1100ms | ease-in-out, infinite | loop | none |
| 12 | Username dot (non-checking) | Status dot | `onb-pop` | 320ms | `cubic-bezier(0.32,0.72,0,1)` | in | none |
| 13 | Sex segmented thumb | Thumb `translateX` | CSS transform transition | 280ms | `cubic-bezier(0.32,0.72,0,1)` | horizontal | `.selection` |
| 14 | Sex label active/idle | Label color + weight | CSS color/font-weight | 220ms | ease | bidirectional | none |
| 15 | Open year picker — backdrop | Backdrop opacity | `onb-backdrop-in` | 220ms | ease | in | `.impactLight` (combined) |
| 16 | Open year picker — sheet | Sheet body | `onb-sheet-in` (translateY 20px to 0, opacity 0.6 to 1) | 320ms | `cubic-bezier(0.32,0.72,0,1)` | up-in | (combined) |
| 17 | Year wheel scroll | Year button sizes/colors | per-item CSS transitions | 160ms | ease | bidirectional | `.selection` on each new center year |
| 18 | Year wheel snap | Wheel scroll position | `scrollTo({behavior:'smooth'})` 120ms after scroll-end | ~300ms | browser smooth scroll | toward snap | none |
| 19 | Close year picker — backdrop | Backdrop | `onb-backdrop-out` | 220ms | ease | out | none |
| 20 | Close year picker — sheet | Sheet body | `onb-sheet-out` (translateY 0 to 24px, opacity 1 to 0) | 280ms | `cubic-bezier(0.32,0.72,0,1)` | down-out | `.selection` on Done |
| 21 | Focus numeric input | Input wrapper background | `bg.tint` tint | 220ms | ease | in | `.selection` |
| 22 | Blur/commit numeric input | Input wrapper background | back to transparent | 220ms | ease | out | `.impactLight` |
| 23 | Tap activity row | Radio circle, label, multiplier | `background` + `border-color` + `color` | 200-220ms | ease | bidirectional | `.selection` |
| 24 | Tap goal card | Icon tile bg + title color | `background` + `color` | 220ms | ease | bidirectional | `.selection` |
| 25 | Tap pace stop dot | Fill bar width + thumb `left` | CSS `width`/`left` transition | 320ms | `cubic-bezier(0.32,0.72,0,1)` | horizontal | `.selection` |
| 26 | Pace stop active/idle | Dot scale | `transform: scale(0.55 to 1.0)` | 220ms | ease | bidirectional | (covered by stop tap) |
| 27 | Reveal hero number mount | 88 pt kcal value | `onb-rise` (translateY 4px to 0, opacity 0.92 to 1) | 540ms | `cubic-bezier(0.32,0.72,0,1)` | up-in | `.notificationSuccess` |
| 28 | Tap "Details" in HeroCard | Ring radii + stroke widths | SVG `r` + `stroke-width` transition | 420ms | `cubic-bezier(0.4,0,0.2,1)` = `.smooth` | bidirectional | `.impactLight` |
| 29 | Tap "Details" | Ring stroke-dashoffset | SVG `stroke-dashoffset` transition | 540ms | `cubic-bezier(0.34,1.56,0.64,1)` = spring overshoot | bidirectional | (covered by #28) |
| 30 | Tap "Details" | Secondary ring opacity | `opacity` transition | 280ms | ease | bidirectional | (covered by #28) |
| 31 | Details chevron | Chevron rotate 0 to 180 deg | `transform: rotate` | 280ms | `cubic-bezier(0.4,0,0.2,1)` = `.smooth` | bidirectional | (covered by #28) |
| 32 | Details panel expand | Macro detail wrapper | `grid-template-rows 0fr to 1fr` | 360ms | `cubic-bezier(0.4,0,0.2,1)` = `.smooth` | expand/collapse | none |
| 33 | Details panel reveal | Inner opacity + translateY | opacity 240ms/100ms delay + translateY 320ms/80ms delay | 240-320ms | ease / smooth | in | none |
| 34 | Macro detail bar fill | Bar inner `width` | CSS width | 540ms | `cubic-bezier(0.34,1.56,0.64,1)` = spring overshoot | grows left to right | none |
| 35 | Tap date title row | Calendar disclosure | `grid-template-rows 0fr to 1fr` + inner opacity/translateY | 360ms | `cubic-bezier(0.4,0,0.2,1)` = `.smooth` | expand/collapse | `.impactLight` |
| 36 | Date title chevron | Chevron rotate 0 to 180 deg | `transform: rotate` | 280ms | `cubic-bezier(0.4,0,0.2,1)` = `.smooth` | bidirectional | (covered by #35) |
| 37 | Tap prev/next week nav | 7-day strip | `wknav-slide-fwd`/`bwd` (translateX 14px to 0 or -14px to 0) | 320ms | `cubic-bezier(0.32,0.72,0,1)` = `AppMotion.pressy` | horizontal | `.selection` |
| 38 | Day chip select | Date number color + weight | CSS color/font-weight | 200ms | ease | bidirectional | `.selection` |
| 39 | Tap meal header (with items) | Chevron rotate 0 to -90 deg | `transform: rotate` | 280ms | `cubic-bezier(0.4,0,0.2,1)` = `.smooth` | bidirectional | `.impactLight` |
| 40 | Meal section expand/collapse | Body `grid-template-rows` + inner opacity/translateY | 360ms / 240ms 80ms delay / 320ms 60ms delay | — | `cubic-bezier(0.4,0,0.2,1)` = `.smooth` | expand/collapse | none |
| 41 | Tap "Add" on meal | Open AddFoodSheet | see #43 | — | — | — | `.impactMedium` |
| 42 | Well-being chip select | Chip bg color | CSS only | 140ms | instant | instant select | `.selection` |
| 43 | Open AddFoodSheet — backdrop | Backdrop opacity | `cal-fade-in` | 200ms | ease | in | `.impactMedium` (combined) |
| 44 | Open AddFoodSheet — sheet | Sheet body | `cal-sheet-up` (translateY 100% to 0) | 280ms | `cubic-bezier(0.32,0.72,0,1)` = `AppMotion.pressy` | up-in | (combined) |
| 45 | Close AddFoodSheet — sheet | Sheet body | `cal-sheet-down` | 260ms | `cubic-bezier(0.32,0.72,0,1)` = `AppMotion.pressy` | down-out | `.selection` |
| 46 | Close AddFoodSheet — backdrop | Backdrop | opacity 1 to 0 | 240ms | ease | out | (combined) |
| 47 | Tap Search in AddFoodSheet | Results region | instant React swap | 0ms | — | — | `.impactLight` |
| 48 | Tap Scan chip | ScannerView mount | `cal-fade-in` | 200ms | ease | in | `.impactMedium` |
| 49 | Scan sweep line | Line top position | `scan-sweep` loop | 1500ms | ease-in-out, infinite | top to bottom | none |
| 50 | Barcode detected | Result card | `cal-fade-in` | 220ms | ease | in | `.notificationSuccess` |
| 51 | Tap Quick chip | QuickAddView mount | `cal-fade-in` | 200ms | ease | in | `.impactMedium` |
| 52 | Quick Add stepper | Kcal number | instant | — | — | — | `.selection` |
| 53 | Open DishConstructor | Modal sheet | `cal-sheet-up` + backdrop `cal-fade-in` | 260ms + 200ms | `cubic-bezier(0.32,0.72,0,1)` | up-in | `.impactMedium` |
| 54 | Add ingredient (sub-sheet) | Secondary sheet | `cal-sheet-up` + `cal-fade-in` | 260ms + 200ms | `cubic-bezier(0.32,0.72,0,1)` | up-in | `.impactLight` |
| 55 | Save dish | Close modal + toast | — | — | — | — | `.notificationSuccess` |
| 56 | Profile theme segmented | Thumb `translateX` | Same as segmented control | 280ms | `cubic-bezier(0.32,0.72,0,1)` | bidirectional | `.selection` |
| 57 | Sign out press | Row opacity | `opacity 1 to 0.6` | 140ms | ease | bidirectional | `.impactHeavy` then `.notificationWarning` |

---

## Onboarding Flow Graph

```
graph TD (Mermaid)

BOOT[Boot — read localStorage]
  |-- false / unset --> WELCOME
  |-- true --> DIARY

WELCOME[01 · Welcome
  No header / no progress
  hero + "Continue with Google"]
  | tap Continue
  v
USERNAME[02 · Username — Step 1 of 6
  live validation · debounce 380ms
  5-state pill: empty/checking/short/invalid/taken/available]
  | status = available
  v
ABOUT[03 · About — Step 2 of 6
  Sex segmented + birth year wheel picker (sub-modal)]
  | Continue
  v
BODY[04 · Body — Step 3 of 6
  Height (cm) + Weight today (kg)]
  | Continue
  v
ACTIVITY[05 · Activity — Step 4 of 6
  5-row radio list (x1.2 – x1.9)]
  | Continue
  v
GOAL[06 · Goal — Step 5 of 6
  Lose / Maintain / Gain cards]
  |-- goal = lose or gain --> PACE
  |-- goal = maintain (SKIP Pace) --> REVEAL

PACE[07 · Pace + Target — Step 6 of 6
  Target weight (kg) + 4-stop slider (0.25 / 0.50 / 0.75 / 1.00 kg/week)]
  | Continue
  v
REVEAL[08 · Reveal — no progress bar
  88 pt kcal hero + macro split
  formula chip]
  | "Start tracking"
  v
COMPLETE[completeOnboarding()
  write localStorage
  tab = calories
  fire toast "Daily target set to N kcal"]
  v
DIARY[Calories tab — AnalyticsScreen]
  |-- tab bar --> PROFILE

PROFILE[Profile tab — ProfileScreen]
  |-- Sign out --> SIGNOUT
  |-- tab bar --> DIARY

SIGNOUT[signOut()
  toast "Signed out"
  clear localStorage
  onboarded = false]
  v
WELCOME (back to start)
```

**Key routing rules:**

1. `Welcome to Username` — "Continue with Google" always succeeds (mocked; wire real OAuth in production).
2. `Username to About` — gated on `status === 'available'`. Continue button disabled otherwise.
3. `Goal to Pace` — only when `goal in {lose, gain}`.
4. `Goal to Reveal` (skip Pace) — when `goal === 'maintain'`.
5. Back from Reveal when `goal === 'maintain'` returns to Goal (not Pace).
6. `About` opens `OnbYearWheel` as a sub-modal (not a navigation destination); Cancel/Done/backdrop dismiss it.
7. `completeOnboarding` atomically writes localStorage + maps draft data to profile + fires toast + sets tab = calories.
8. Sign Out: `signOut()` fires toast "Signed out" then `restartOnboarding()` clears localStorage, `onboarded = false`, re-renders to Welcome.

---

## Deviations from CLAUDE.md §10.1–§10.8

### ALIGNED (not deviations — documenting for clarity)

1. **Penna Blue primary accent.** The prototype uses `#6b7a92` (light) as `--accent-system` and all onboarding accents. CLAUDE.md §10.7 has been updated to Penna Blue as the primary. Fully aligned.

2. **Week nav date selection — no filled pills.** `WeekNav` uses bolder weight + `accent.system` color only (no filled background), with a 4 pt dot below today. This matches CLAUDE.md §10.2 exactly. Aligned.

3. **WellbeingCard insight accent.** Uses `accent.system` (Penna Blue) for the system sparkle icon and label — a primary action/system color, not decorative hue. Aligned with §10.7.

4. **Distinct macro hues on ring.** The wellness palette assigns distinct hues per ring (Penna Blue / magenta / Farmer's Green). CLAUDE.md §10.3 explicitly names the "hybrid macro color rule" that allows this for ring fills sourced from `design-tokens.md`. Aligned.

### DEVIATIONS (prototype shows something forbidden by §10.1–§10.8)

**DEV-1 — Glass on content-surface cards (§10.1)**
The prototype applies `backdropFilter: 'blur(40px) saturate(180%)'` on `GlassCard`, `BentoTile`, and `OnbBento` — all content-level cards. CLAUDE.md §10.1 states glass applies only to the navigation/control layer (top bar, tab bar, sheet headers, toast). Content cards must not use `backdropFilter`.
**Caloriest-correct alternative:** Use `bg.elevated` as a plain fill (`rgba(255,255,255,0.72)`) with the `--shadow-glass` inset border only, NO `backdropFilter`. In SwiftUI, `GlassCard` becomes a plain `.background(.thinMaterial)` or a flat `Color(uiColor: .secondarySystemGroupedBackground)`. Apply `.glassEffect(.regular)` only on NavBar, CaloriestTabBar, Sheet header, and Toast.

**DEV-2 — Drop-shadow gradient overlay on DishConstructor hero card (§10.8)**
`DishConstructorScreen` applies a decorative gradient tint (`linear-gradient(135deg, rgba(0,122,255,0.10), rgba(255,149,0,0.08))`) over the GlassCard hero. CLAUDE.md §10.8 forbids drop shadows and decorative treatments on cards.
**Caloriest-correct alternative:** Remove the gradient. Use a standard `bg.elevated` card with `--shadow-glass` inset border. Visual hierarchy comes from `bg.base` vs `bg.elevated` contrast.

**DEV-3 — Toggle uses `accent.carbs` for "on" state (§10.7)**
`Toggle` in `Primitives.jsx` fills the track with `accent.carbs` (Farmer's Market Green) when on. CLAUDE.md §10.7 restricts hue differentiation to semantic-meaning contexts (macros, positive/negative validation). A generic toggle on-state has no macro meaning.
**Caloriest-correct alternative:** Use `accent.system` (Penna Blue `#6b7a92`) for toggle-on state, matching all other active/CTA indicators.

**DEV-4 — WeightLineChart uses `accent.carbs` for weight trend (§10.7)**
`WeightLineChart` renders the sparkline in `accent.carbs` (Farmer's Market Green). This chart is deferred (v1.1), but when it ships, `accent.carbs` must not be reused outside macro identification.
**Caloriest-correct alternative:** Use `accent.system` (Penna Blue) for the weight trend line. Do not use `accent.carbs`.

**DEV-5 — WeeklyBarChart uses `accent.protein` for non-today bars (§10.7)**
Past-day bars render in `accent.protein` (bright Penna Blue variant) at 0.85 opacity, which is a macro-semantic color. Non-macro bar fills should avoid hues associated with macros.
**Caloriest-correct alternative:** Use `accent.system` for all bars (full opacity today, 0.70 opacity past days). `accent.warn` (amber) stays for over-budget bars as a warning signal — this is semantically correct.

**DEV-6 — WellbeingCard, WeeklyBarChart, WeightLineChart in v1 Calories tab (CLAUDE.md §6.0)**
The prototype includes WellbeingCard, WeeklyBarChart, and WeightLineChart rendered directly in `AnalyticsScreen`. CLAUDE.md §6.0 explicitly defers the Insights tab (charts, wellbeing, streak) to v1.1. The v1 Calories tab ships only: date strip, HeroCard (ring + remaining metric), and 4 meal sections.
**Caloriest-correct alternative:** Do not render these components in v1. Remove from `AnalyticsScreen` layout. Keep the model/repository code in place for v1.1.

**DEV-7 — DishConstructorScreen in v1 (CLAUDE.md §6.0)**
`DishConstructorScreen.jsx` exists and is wired in `App.jsx`. CLAUDE.md §6.0 defers the Recipe Builder UI to v1.1.
**Caloriest-correct alternative:** Do not ship this screen in v1. The `Domain/Dish` model and `DishRepository` stay in the codebase.

**Summary: 5 functional deviations (DEV-1 through DEV-5) + 2 scope violations (DEV-6, DEV-7). 3 items assessed as aligned (Penna Blue accent, week-nav day selection, WellbeingCard insight accent).**
