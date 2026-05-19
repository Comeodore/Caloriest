# Caloriest Design Tokens — extracted from the design handoff

> Generated on 2026-05-19. Source: `docs/design_handoff/` (HANDOFF.md + PROTOTYPE_SPEC.md + source/).
> When the handoff bundle updates, re-run the design-fetcher agent.

---

## Colors

### App tokens — `source/colors_and_type.css`

#### Surfaces

| Token | Hex / value (light) | Hex / value (dark) | Source line | Usage |
|---|---|---|---|---|
| `--bg-base` | `#F2F2F7` | `#000000` | `colors_and_type.css:19 / 63` | Page-level background (iOS grouped-list background) |
| `--bg-elevated` | `rgba(255,255,255,0.60)` | `rgba(30,30,30,0.60)` | `colors_and_type.css:20 / 64` | Primary Liquid Glass surface (GlassCard, BentoTile, Sheet body) |
| `--bg-overlay` | `rgba(255,255,255,0.40)` | `rgba(44,44,46,0.50)` | `colors_and_type.css:21 / 65` | Nested / deeper glass layer |
| `--bg-tint` | `rgba(120,120,128,0.12)` | `rgba(118,118,128,0.24)` | `colors_and_type.css:22 / 66` | iOS native fill — search bars, button backgrounds |
| `--bg-tint-strong` | `rgba(120,120,128,0.20)` | `rgba(118,118,128,0.36)` | `colors_and_type.css:23 / 67` | Pressed / focused variant of tint |

#### Text

| Token | Hex / value (light) | Hex / value (dark) | Source line | Usage |
|---|---|---|---|---|
| `--text-primary` | `#1D1D1F` | `#FFFFFF` | `colors_and_type.css:26 / 69` | Body copy, headings, primary labels |
| `--text-secondary` | `#6E6E73` | `#EBEBF5` | `colors_and_type.css:27 / 70` | Subtitles, metadata, units |
| `--text-tertiary` | `rgba(60,60,67,0.50)` | `rgba(235,235,245,0.55)` | `colors_and_type.css:28 / 71` | Placeholder, chevrons, decorative |
| `--text-on-accent` | `#FFFFFF` | `#FFFFFF` | `colors_and_type.css:29 / 72` | Text on filled accent surfaces |
| `--text-link` | `#007AFF` | `#0A84FF` | `colors_and_type.css:30 / 73` | Hyperlinks, Cancel/Done nav buttons |

#### Semantic accents — shared across light and dark

| Token | Value (both themes) | Source line | Usage |
|---|---|---|---|
| `--accent-protein` | `#FF3B30` | `colors_and_type.css:33` | Protein ring/pill, sign-out row |
| `--accent-fat` | `#FFCC00` | `colors_and_type.css:34` | Fat ring/pill |
| `--accent-carbs` | `#34C759` | `colors_and_type.css:35` | Carbs ring/pill, toast checkmark, weight sparkline |
| `--accent-system` | `#007AFF` | `colors_and_type.css:36` | Links, primary CTA, scan tint, selected day dot |
| `--accent-warn` | `#FF9500` | `colors_and_type.css:37` | Quick chip, over-goal bar, warnings |

#### Borders / separators

| Token | Value (light) | Value (dark) | Source line | Usage |
|---|---|---|---|---|
| `--border-glass` | `rgba(255,255,255,0.50)` | `rgba(255,255,255,0.15)` | `colors_and_type.css:40 / 75` | Top-left inset of GlassCard shadow recipe |
| `--border-glass-dark` | `rgba(0,0,0,0.05)` | `rgba(0,0,0,0.40)` | `colors_and_type.css:41 / 76` | Bottom-right inset of GlassCard shadow recipe |
| `--separator` | `rgba(60,60,67,0.18)` | `rgba(84,84,88,0.65)` | `colors_and_type.css:42 / 77` | 0.5 px row dividers inside cards and lists |

#### Shadow / filter recipes

| Token | Value (light) | Value (dark) | Source line | Usage |
|---|---|---|---|---|
| `--shadow-float` | `0 8px 24px rgba(0,0,0,0.08)` | `0 8px 24px rgba(0,0,0,0.40)` | `colors_and_type.css:45 / 79` | Onboarding CTA pill, floating chrome |
| `--shadow-glass` | `inset 1px 1px 0 --border-glass, inset -1px -1px 0 --border-glass-dark` | same formula with dark vars | `colors_and_type.css:46-48` | Applied to every GlassCard / BentoTile via `boxShadow` |
| `--filter-glass` | `blur(40px) saturate(180%)` | same | `colors_and_type.css:51` | `backdropFilter` on all glass surfaces |
| `--filter-glass-strong` | `blur(60px) saturate(200%)` | same | `colors_and_type.css:52` | Sheet body (AddFoodSheet) |

#### Scenery

| Token | Value (light) | Value (dark) | Source line | Usage |
|---|---|---|---|---|
| `--scenery` | 3-stop radial: warm `#ffd4a8`, cool `#b9d6ff`, pink `#f7c0e0` | 3-stop radial: muted reds `rgba(120,40,40,0.5)`, blues `rgba(30,60,120,0.5)`, purples `rgba(80,30,80,0.4)` | `colors_and_type.css:55-58 / 85-88` | Page-level ambient wash; applied to `<body>` background |

### Brand chrome — `source/screens/OnboardingScreen.jsx`

Hardcoded literal hex values on decorative chrome that intentionally does NOT track the macro accents. Reserved for `--onb-*`-scoped surfaces (Welcome brand dot, future onboarding chrome). Macro accents (`accent.protein / accent.fat / accent.carbs / accent.calories`) are reserved for the macro detail row + chart lines per CLAUDE.md §11.

| Token | Value (light) | Value (dark) | Source line | Usage |
|---|---|---|---|---|
| `brand.olive` | `#8f917c` | `#8f917c` | `OnboardingScreen.jsx:441` | Welcome brand dot (fill + outer-glow ring) |

The brand dot uses a literal hex inline in `OnboardingScreen.jsx:441` — no theme variant is defined in either `colors_and_type.css` or `palette-wellness.css`, so light and dark render with the same value. Visually it coincides with the wellness palette's `--accent-carbs` (`#8f917c`) but the two are semantically distinct: macro accents drive macro UI; `brand.olive` drives onboarding chrome.

### Wellness palette overrides — `source/palette-wellness.css`

This file redefines ring-specific accent tokens and is loaded after `colors_and_type.css`. It provides the `--accent-calories` / `--ring-tint-*` tokens that `MorphingRing` references.

| Token | Value (light) | Value (dark) | Source line | Usage |
|---|---|---|---|---|
| `--accent-calories` | `#b08a5a` (muted amber) | `#cda87a` | `palette-wellness.css:80 / 92` | Outer kcal ring fill |
| `--accent-protein` (wellness override) | `#6f8bbf` (brighter Penna Blue) | `#a8c0e8` | `palette-wellness.css:82 / 93` | Protein ring fill (overrides `colors_and_type.css` red) |
| `--accent-fat` (wellness override) | `#d04f8d` (vivid magenta) | `#e87aaf` | `palette-wellness.css:84 / 94` | Fat ring fill (overrides yellow) |
| `--accent-carbs` (wellness override) | `#8f917c` (Farmer's Market Green) | `#a8aa90` | `palette-wellness.css:85 / 95` | Carbs ring fill (overrides green) |
| `--ring-tint-protein` | `rgba(31,31,31,0.07)` | `rgba(245,244,247,0.10)` | `palette-wellness.css:86 / 96` | Protein ring track background |
| `--ring-tint-fat` | `rgba(31,31,31,0.07)` | `rgba(245,244,247,0.10)` | `palette-wellness.css:87 / 97` | Fat ring track background |
| `--ring-tint-carbs` | `rgba(31,31,31,0.07)` | `rgba(245,244,247,0.10)` | `palette-wellness.css:88 / 98` | Carbs ring track background |
| `--ring-tint-calories` | `rgba(31,31,31,0.07)` | `rgba(245,244,247,0.10)` | `palette-wellness.css:89 / 99` | Kcal ring track background |

### Onboarding-scoped tokens — `source/screens/OnboardingScreen.jsx`

Layered onto the onboarding root `<div>` via `ONB_TOKENS_LIGHT` / `ONB_TOKENS_DARK` objects. Descendants resolve `--onb-*` first; the app tokens still resolve underneath for shared primitives.

| Token | Value (light) | Value (dark) | Source line | Usage |
|---|---|---|---|---|
| `--onb-bg` | `#f5f4f7` | `#181819` | `OnboardingScreen.jsx:32 / 52` | Onboarding root background |
| `--onb-elevated` | `rgba(255,255,255,0.78)` | `rgba(46,46,49,0.66)` | `OnboardingScreen.jsx:33 / 53` | OnbBento card background |
| `--onb-tint` | `rgba(31,31,31,0.05)` | `rgba(255,255,255,0.07)` | `OnboardingScreen.jsx:34 / 54` | Subtle fill for segmented track, picker highlight band |
| `--onb-tint-strong` | `rgba(31,31,31,0.10)` | `rgba(255,255,255,0.12)` | `OnboardingScreen.jsx:35 / 55` | Pressed tint, description chip background |
| `--onb-text` | `#1f1f1f` | `#f5f4f7` | `OnboardingScreen.jsx:36 / 56` | Primary text during onboarding |
| `--onb-text-sec` | `#6b6b70` | `#c9c8ce` | `OnboardingScreen.jsx:37 / 57` | Secondary labels, units, footnotes |
| `--onb-text-ter` | `rgba(31,31,31,0.42)` | `rgba(245,244,247,0.50)` | `OnboardingScreen.jsx:38 / 58` | Tertiary: multiplier labels idle, chevrons |
| `--onb-accent` | `#6b7a92` (Penna Blue) | `#7B9CFF` | `OnboardingScreen.jsx:39 / 59` | Active radio/segmented fills, progress strip, slider fill |
| `--onb-cta` | `#6b7a92` | `#6B89F0` | `OnboardingScreen.jsx:40 / 60` | OnbCta pill background |
| `--onb-positive` | `#34A853` | `#4ec56a` | `OnboardingScreen.jsx:41 / 61` | "Available" pill on username step |
| `--onb-negative` | `#c4503a` | `#d97564` | `OnboardingScreen.jsx:42 / 62` | "Taken" / "Invalid" pill |
| `--onb-warn` | `#b08a5a` | `#cda87a` | `OnboardingScreen.jsx:43 / 63` | "Too short" pill (amber) |
| `--onb-border` | `rgba(255,255,255,0.55)` | `rgba(255,255,255,0.12)` | `OnboardingScreen.jsx:44 / 64` | Top-left inset shadow on OnbBento |
| `--onb-border-dark` | `rgba(31,31,31,0.04)` | `rgba(0,0,0,0.30)` | `OnboardingScreen.jsx:45 / 65` | Bottom-right inset shadow on OnbBento |
| `--onb-separator` | `rgba(31,31,31,0.22)` | `rgba(255,255,255,0.22)` | `OnboardingScreen.jsx:46 / 66` | Hairline rows inside OnbBento (stronger than app default) |
| `--onb-scenery` | 3-stop radial: Penna Blue `rgba(185,199,224,0.45)` + warm `rgba(235,219,211,0.55)` + olive `rgba(143,145,124,0.18)` | 2-stop: cool `rgba(80,100,130,0.35)` + warm-brown `rgba(130,110,95,0.30)` | `OnboardingScreen.jsx:47-50 / 68-70` | Onboarding ambient background wash |

---

## Typography

Source: `source/colors_and_type.css` lines 110–227. Font family variables defined at lines 111–114.

### Font families

| Token | Stack | Source line | Usage |
|---|---|---|---|
| `--font-display` | `"SF Pro Display"`, -apple-system, BlinkMacSystemFont, "Segoe UI", system-ui, sans-serif | `colors_and_type.css:111` | Large titles, section headings, hero headings |
| `--font-text` | `"SF Pro Text"`, -apple-system, BlinkMacSystemFont, "Segoe UI", system-ui, sans-serif | `colors_and_type.css:112` | Body copy, labels, buttons, callouts, subheads, footnotes, captions |
| `--font-rounded` | `"SF Pro Rounded"`, "SF Pro Display", -apple-system, system-ui, sans-serif | `colors_and_type.css:113` | Hero metrics, ring labels, numeric values, date strip numbers |
| `--font-mono` | `ui-monospace, "SF Mono", Menlo, Consolas, monospace` | `colors_and_type.css:114` | Onboarding step counter ("Step 1 of 6") |

### Type scale

| Token | Size (pt/px) | Weight | Line height | Letter spacing | Source line | Family | Usage |
|---|---|---|---|---|---|---|---|
| `--t-hero` / `.t-hero` | 48 | 700 | 1.0 | -1 px | `colors_and_type.css:116 / 131-137` | Rounded | HeroMetric value (Calories tab remaining number) |
| `--t-large-title` / `.t-large-title` | 34 | 700 | 1.12 | 0.37 px | `colors_and_type.css:117 / 138-142` | Display | Tab screen titles ("Profile"), LargeTitle component |
| `--t-title-1` / `.t-title-1` | 28 | 700 | 1.21 | 0.36 px | `colors_and_type.css:118 / 143-147` | Display | OnbHead title (step headings) |
| `--t-title-2` / `.t-title-2` | 22 | 700 | 1.27 | 0.35 px | `colors_and_type.css:119 / 148-152` | Display | Meal section names (Breakfast / Lunch etc.), date strip day numbers |
| `--t-title-3` / `.t-title-3` | 20 | 600 | 1.25 | 0.38 px | `colors_and_type.css:120 / 153-157` | Display | Profile name |
| `--t-headline` / `.t-headline` | 17 | 600 | 1.29 | -0.43 px | `colors_and_type.css:121 / 158-162` | Text | Section headers, food row names, sheet title |
| `--t-body` / `.t-body` | 17 | 400 | 1.29 | -0.43 px | `colors_and_type.css:122 / 163-167` | Text | Body copy, ListRow labels, search input |
| `--t-callout` / `.t-callout` | 16 | 400 | 1.31 | -0.32 px | `colors_and_type.css:123 / 168-172` | Text | Callout text |
| `--t-subhead` / `.t-subhead` | 15 | 400 | 1.33 | -0.24 px | `colors_and_type.css:124 / 173-177` | Text | Subheadings (color: `--text-secondary` explicit) |
| `--t-footnote` / `.t-footnote` | 13 | 400 | 1.38 | -0.08 px | `colors_and_type.css:125 / 178-182` | Text | Footnotes, help text, metadata |
| `--t-caption-1` / `.t-caption-1` | 12 | 400 | — | — | `colors_and_type.css:126 / 183-187` | Text | Captions |
| `--t-caption-2` / `.t-caption-2` | 11 | 500 | — | 0.06 px | `colors_and_type.css:127 / 188-193` | Text | Uppercase labels (ALL CAPS + `text-transform: uppercase`) |

#### Special sizes not in the scale (used inline)

| Element | Size | Weight | Family | Source line | Context |
|---|---|---|---|---|---|
| Reveal hero kcal | 88 px | 700 | Rounded | `OnboardingScreen.jsx:1347` | The "YOUR DAILY TARGET" number on Reveal step |
| Onboarding h1 (Welcome) | 38 px | 700 | Display | `OnboardingScreen.jsx:449` | "Track what you eat. Honestly" |
| Date strip h1 | 30 px | 700 | Display | `AnalyticsScreen.jsx:76` | "Tue, 19 May" title row |
| BirthYear display (About) | 48 px | 700 | Rounded | `OnboardingScreen.jsx:651` | Large year number in the tappable year card |
| NumericRow input (Body / Pace) | 44 px | 700 | Rounded | `OnboardingScreen.jsx:973` | Height / weight / target-weight large editable value |
| Weekly-pace big display | 28 px | 700 | Rounded | `OnboardingScreen.jsx:1214` | "{pace} kg / week" on Pace step |
| HeroCard remaining | 36 px | 700 | Rounded | `AnalyticsScreen.jsx:324` | Remaining kcal number |
| Weekly bar chart / sparkline avg | 24 px | 700 | Rounded | `AnalyticsScreen.jsx:609` | "1,820 kcal/day" |
| QuickAdd kcal stepper | 56 px | 700 | Rounded | `AddFoodSheet.jsx:585` | Large kcal number in Quick Add |

---

## Spacing

Base unit: **4 pt**. Source: `source/colors_and_type.css:207-209`.

| Token | Value | Token | Value |
|---|---|---|---|
| `--s-1` | 4 px | `--s-8` | 32 px |
| `--s-2` | 8 px | `--s-12` | 48 px |
| `--s-3` | 12 px | `--s-16` | 64 px |
| `--s-4` | 16 px | `--safe-x` | 16 px (horizontal screen margins) |
| `--s-5` | 20 px | | |
| `--s-6` | 24 px | | |

Note: `--s-7` (28 px), `--s-9` (36 px), `--s-10` (40 px), `--s-11` (44 px) are not defined as tokens but values of 28, 36, 40, 44 appear inline across the JSX. Screen-level horizontal padding is consistently `16 px` (`--safe-x`). Onboarding screens use `20 px` horizontal padding on the content area (`OnboardingScreen.jsx:413`).

---

## Corner radii

Source: `source/colors_and_type.css:211-214`.

| Token | Value | Source line | Usage |
|---|---|---|---|
| `--r-input` | 10 px | `colors_and_type.css:211` | Input wrappers (OnbNumericRow focus background) |
| `--r-card` | 20 px | `colors_and_type.css:212` | GlassCard, BentoTile, OnbBento default |
| `--r-sheet` | 28 px | `colors_and_type.css:213` | AddFoodSheet top corners, OnbYearWheel sheet body top corners |
| `--r-pill` | 999 px | `colors_and_type.css:214` | All capsule buttons (OnbCta, Button, status pills, date/week chip dots) |

#### Additional radii used inline (not tokenised)

| Value | Source | Usage |
|---|---|---|
| 14 px | `Primitives.jsx:225` / `AddFoodSheet.jsx:128` | ListGroup inner GlassCard, ActionChip |
| 12 px | `OnboardingScreen.jsx:694` | OnbSexSeg segmented control outer container |
| 9 px | `OnboardingScreen.jsx:705` | OnbSexSeg thumb |
| 9 px | `Primitives.jsx:184` | SegmentedControl outer container |
| 7 px | `Primitives.jsx:191` | SegmentedControl thumb |
| 16 px | `OnboardingScreen.jsx:1363` | Reveal formula chip |
| 12 px | `AddFoodSheet.jsx:57` | Search input row in AddFoodSheet |
| 10 px | `OnboardingScreen.jsx:958` | OnbNumericRow focused input background |

---

## Motion curves

Source: `source/colors_and_type.css` (referenced in §11.3 of CLAUDE.md), `PROTOTYPE_SPEC.md §1`, `source/screens/OnboardingScreen.jsx`, `source/screens/AnalyticsScreen.jsx`.

| Token | CSS curve | Use | Source |
|---|---|---|---|
| `AppMotion.standard` | `cubic-bezier(0.32, 0.72, 0, 1)` | iOS spring-feel — onboarding step transitions (`onb-fwd` / `onb-bwd`), sheet enter (`cal-sheet-up`), segmented thumb (OnbSexSeg), weekly-strip slide (`wknav-slide-fwd/bwd`), pace slider fill/thumb, status pill (`onb-fade-up`), Reveal hero (`onb-rise`), brand dot (`onb-pop`) | `OnboardingScreen.jsx:247` / `PROTOTYPE_SPEC.md §1` |
| `AppMotion.ease` | `cubic-bezier(0.4, 0, 0.2, 1)` | Standard ease — disclosure grid-row expand/collapse, chevron rotation, ring `r` / `stroke-width` transitions, progress strip fill, `SegmentedControl` thumb (Primitives) | `AnalyticsScreen.jsx:86` / `Primitives.jsx:196` / `PROTOTYPE_SPEC.md §1` |
| `AppMotion.overshoot` | `cubic-bezier(0.34, 1.56, 0.64, 1)` | Spring overshoot — ring `stroke-dashoffset` (540 ms), macro detail progress bar fill (540 ms) | `AnalyticsScreen.jsx:459` / `AnalyticsScreen.jsx:409` / `PROTOTYPE_SPEC.md §1` |

### Keyframe catalogue

| Name | Definition | Duration | Curve | Source |
|---|---|---|---|---|
| `onb-fwd` | `translateX(24px → 0)` | 360 ms | `AppMotion.standard` | `OnboardingScreen.jsx:97-100` |
| `onb-bwd` | `translateX(-24px → 0)` | 360 ms | `AppMotion.standard` | `OnboardingScreen.jsx:101-104` |
| `onb-rise` | `opacity(0.92→1) + translateY(4px→0)` | 540 ms | `AppMotion.standard` | `OnboardingScreen.jsx:105-108` |
| `onb-pop` | `scale(0.7 → 1.06 → 1)` | 420 ms | `AppMotion.standard` | `OnboardingScreen.jsx:109-113` |
| `onb-pulse` | `opacity(0.55↔1) + scale(1↔1.12)` | 1100 ms ease-in-out, infinite | ease-in-out | `OnboardingScreen.jsx:114-117` |
| `onb-fade-up` | `opacity(0.4→1) + translateY(8px→0)` | 220–280 ms | `AppMotion.standard` | `OnboardingScreen.jsx:118-121` |
| `onb-sheet-in` | `translateY(20px→0) + opacity(0.6→1)` | 320 ms | `AppMotion.standard` | `OnboardingScreen.jsx:122-125` |
| `onb-sheet-out` | `translateY(0→24px) + opacity(1→0)` | 280 ms | `AppMotion.standard` | `OnboardingScreen.jsx:126-129` |
| `onb-backdrop-in` | `opacity(0.5→1)` | 220 ms | ease | `OnboardingScreen.jsx:130-133` |
| `onb-backdrop-out` | `opacity(1→0)` | 220 ms | ease | `OnboardingScreen.jsx:134-137` |
| `cal-fade-in` | `opacity(0→1) + translateY(8px→0)` | 200 ms | ease | `Primitives.jsx:333` |
| `cal-sheet-up` | `translateY(100%→0)` | 280 ms | `AppMotion.standard` | `Primitives.jsx:334` / `AddFoodSheet.jsx:464` |
| `cal-sheet-down` | `translateY(0→100%)` | 260 ms | `AppMotion.standard` | `AddFoodSheet.jsx:486` |
| `cal-toast-in` | `opacity(0→1) + translateY(12px→0) + scale(0.96→1)` | 280 ms | `AppMotion.standard` | `Primitives.jsx:335` / `PROTOTYPE_SPEC.md §1` |
| `scan-sweep` | top `6%→94%→6%` (sweep line) | 1500 ms ease-in-out, infinite | ease-in-out | `AddFoodSheet.jsx:299` |
| `wknav-slide-fwd` | `opacity(0→1) + translateX(14px→0)` | 320 ms | `AppMotion.standard` | `AnalyticsScreen.jsx:244-247` |
| `wknav-slide-bwd` | `opacity(0→1) + translateX(-14px→0)` | 320 ms | `AppMotion.standard` | `AnalyticsScreen.jsx:248-251` |

---

## Haptics

Source: `PROTOTYPE_SPEC.md §1`. One row per discrete transition. Values follow `UIImpactFeedbackGenerator` / `UISelectionFeedbackGenerator` / `UINotificationFeedbackGenerator` vocabulary.

| Trigger | Target haptic | PROTOTYPE_SPEC.md reference |
|---|---|---|
| Theme switch (Tweaks / Profile segmented) | `selection` | §1 Global / chrome |
| Tab-bar press (Calories ↔ Profile) | `selection` | §1 Global / chrome |
| Tab-bar icon color change | `selection` | §1 Global / chrome |
| Toast appear (food added, onboarding complete, dish saved) | `notification.success` | §1 Global / chrome |
| Next step (`goNext`) | `selection` | §1 Onboarding — step transitions |
| Back step (`goBack`) | `selection` | §1 Onboarding — step transitions |
| Back button press (scale 0.92) | `impact.light` | §1 Onboarding — step transitions |
| Status pill swap — any state change | `selection` | §1 Onboarding — Username (02) |
| Status pill — `taken` or `invalid` result | `notification.warning` | §1 Onboarding — Username (02) |
| Status pill — `available` result | `notification.success` (once) | §1 Onboarding — Username (02) |
| Open year picker (backdrop + sheet) | `impact.light` | §1 Onboarding — About (03) |
| Wheel scroll — each new centered year | `selection` | §1 Onboarding — About (03) |
| Close year picker via Done | `selection` | §1 Onboarding — About (03) |
| Focus numeric input (Body / Pace rows) | `selection` | §1 Onboarding — Body (04) & Pace (07) |
| Blur / Enter commit on numeric input | `impact.light` | §1 Onboarding — Body (04) & Pace (07) |
| Tap activity row (Activity step) | `selection` | §1 Onboarding — Activity (05) |
| Tap goal card (Goal step) | `selection` | §1 Onboarding — Goal (06) |
| Tap pace stop dot | `selection` | §1 Onboarding — Pace (07) |
| Reveal hero kcal number appears | `notification.success` | §1 Onboarding — Reveal (08) |
| Back button press on Reveal | `impact.light` | §1 Onboarding — Reveal (08) |
| Tap "Details" on HeroCard (expand/collapse MorphingRing) | `impact.light` | §1 Calories tab — Hero card |
| Tap title row to open/close calendar disclosure | `impact.light` | §1 Calories tab — Date strip / WeekNav |
| Tap ‹ / › week navigation arrows | `selection` | §1 Calories tab — Date strip / WeekNav |
| Tap day chip | `selection` | §1 Calories tab — Date strip / WeekNav |
| Tap meal header (expand/collapse) | `impact.light` | §1 Calories tab — Meal section |
| Tap "Add" on a meal | `impact.medium` | §1 Calories tab — Meal section |
| Tap well-being card header | `selection` | §1 Calories tab — Well-being |
| Pick well-being state chip | `selection` | §1 Calories tab — Well-being |
| Clear well-being state (×) | `impact.light` | §1 Calories tab — Well-being |
| Open sheet (backdrop + body) | `impact.medium` | §1 Add-food sheet |
| Close sheet (Cancel / backdrop / Done) | `selection` | §1 Add-food sheet |
| Tap Search button inside sheet | `impact.light` | §1 Add-food sheet |
| Open Scan mode | `impact.medium` | §1 Add-food sheet |
| Barcode detected | `notification.success` | §1 Add-food sheet |
| Open Vision mode | `impact.medium` | §1 Add-food sheet |
| Vision result card appears | `notification.success` | §1 Add-food sheet |
| Quick Add ±10 steppers | `selection` | §1 Add-food sheet |
| Open dish constructor | `impact.medium` | §1 Dish constructor |
| Open add-ingredient sub-sheet | `impact.light` | §1 Dish constructor |
| Save dish | `notification.success` | §1 Dish constructor |
| Theme segmented swap (Profile) | `selection` | §1 Profile |
| Sign-out press | `impact.heavy` then `notification.warning` | §1 Profile |

---

## Components

### `GlassCard` — `source/components/Primitives.jsx:7`

Canonical Liquid Glass content container for the **main app** (non-onboarding surfaces).

- Background: `var(--bg-elevated)` — `rgba(255,255,255,0.60)` light / `rgba(30,30,30,0.60)` dark
- Backdrop filter: `blur(40px) saturate(180%)` (`--filter-glass`)
- Box shadow: `inset 1px 1px 0 var(--border-glass), inset -1px -1px 0 var(--border-glass-dark)`
- Default radius: 20 px (`--r-card`)
- Default padding: 16 px
- Text color: `var(--text-primary)`
- Props: `radius`, `padding`, `style`, passthrough `...rest`

> CLAUDE.md §11.2 constraint: `GlassCard` uses `backdropFilter` as a custom surface filter — it is NOT a `.glassEffect` material. Map to a custom SwiftUI `View` with `background(.ultraThinMaterial)` + custom blur modifier rather than `.glassEffect(_:in:)`.

### `BentoTile` — `source/screens/AnalyticsScreen.jsx:138`

Identical recipe to `GlassCard` but defined locally in `AnalyticsScreen`. Used for HeroCard, WeekNav card, WeightLineChart, WellbeingCard, and MealSection card bodies.

- Background: `var(--bg-elevated)`
- Backdrop filter: `blur(40px) saturate(180%)`
- Box shadow: `inset 1px 1px 0 var(--border-glass), inset -1px -1px 0 var(--border-glass-dark)`
- Default radius: 20 px
- Default padding: 16 px
- Props: `padding`, `radius`, `style`, `onClick`

### `Button` — `source/components/Primitives.jsx:31`

Capsule button. Four variants, three sizes.

- Radius: 999 px (pill)
- Heights: `small` = 32 px, `regular` = 44 px, `large` = 56 px
- Padding: `small` = `0 14px`, `regular` = `0 20px`, `large` = `0 24px`
- Font: `--font-text`, `regular`/`large` = 17 px 600, `small` = 15 px 600, letter-spacing -0.43 px
- Pressed: `scale(0.97)`, `opacity(0.7)`, transition `120ms ease`
- Disabled: `opacity(0.4)`

| Variant | Background | Color | Source line |
|---|---|---|---|
| `primary` | `var(--accent-system)` = `#007AFF` | `#FFFFFF` | `Primitives.jsx:40` |
| `destructive` | `var(--accent-protein)` = `#FF3B30` | `#FFFFFF` | `Primitives.jsx:41` |
| `secondary` | `rgba(0,122,255,0.16)` | `var(--text-link)` | `Primitives.jsx:42` |
| `tertiary` | `var(--bg-elevated)` + blur | `var(--text-primary)` | `Primitives.jsx:43-50` |

### `OnbCta` — `source/screens/OnboardingScreen.jsx:385`

Bottom-pinned primary CTA for onboarding screens.

- Height: 52 px
- Radius: 999 px (pill)
- Background: `var(--onb-cta)` — `#6b7a92` light / `#6B89F0` dark
- Color: `#ffffff`
- Font: `--font-text`, 17 px, weight 600, letter-spacing -0.43 px
- Box shadow (active): `0 10px 20px rgba(107,122,146,0.18)`
- Pressed: `scale(0.98)`, `opacity(0.85)`, transition `140ms ease`
- Disabled: `opacity(0.45)`, no shadow
- Container padding: `6px 20px 18px` (bottom pinned)
- Source: `OnboardingScreen.jsx:385-411`

### Welcome CTA ("Continue with Google") — `source/screens/OnboardingScreen.jsx:457`

Distinct from `OnbCta` — glass pill, not filled Penna Blue.

- Height: 56 px
- Radius: 999 px
- Background: `var(--onb-elevated)` with `backdropFilter: blur(40px) saturate(180%)`
- Box shadow: `inset 1px 1px 0 var(--onb-border), inset -1px -1px 0 var(--onb-border-dark)`
- Color: `var(--onb-text)`
- Font: `--font-text`, 17 px, weight 600, letter-spacing -0.43 px
- Leading "G" badge: 22×22 px circle, `--onb-tint-strong` background, 13 px bold

### `SegmentedControl` — `source/components/Primitives.jsx:177`

Two-segment control used in Profile (Light / Dark).

- Outer container: `--bg-tint` background, radius 9 px, padding 2 px, height 32 px
- Thumb: `--bg-elevated` + `blur(20px) saturate(180%)` + `inset 1px 1px 0 --border-glass` + `0 3px 8px rgba(0,0,0,0.12)`, radius 7 px
- Thumb animation: `translateX(calc(100% * idx))`, 220 ms `AppMotion.ease`
- Label font: `--font-text`, 13 px; active = weight 600, idle = weight 500; color always `--text-primary`

### `OnbSexSeg` — `source/screens/OnboardingScreen.jsx:683`

Three-segment sex selector used in About step.

- Outer container: `--onb-tint` background, radius 12 px, padding 3 px
- Thumb: `--onb-elevated` + `0 3px 8px rgba(0,0,0,0.10) + inset 1px 1px 0 --onb-border`, radius 9 px
- Thumb animation: `translateX(calc(100% * idx))`, 280 ms `AppMotion.standard`
- Option height: 34 px
- Label font: `--font-text`, 13.5 px; active = weight 600, color `--onb-text`; idle = weight 500, color `--onb-text-sec`; transition 220 ms ease
- Source: `OnboardingScreen.jsx:683-719`

### `OnbBento` — `source/screens/OnboardingScreen.jsx:349`

Onboarding-scoped glass card. Identical recipe to `GlassCard` but uses `--onb-*` tokens.

- Background: `var(--onb-elevated)`
- Backdrop filter: `blur(40px) saturate(180%)`
- Box shadow: `inset 1px 1px 0 var(--onb-border), inset -1px -1px 0 var(--onb-border-dark)`
- Radius: 20 px
- Props: `children`, `style`, `onClick`

### `OnbHeader` — `source/screens/OnboardingScreen.jsx:259`

Back button + step counter + 6-segment progress strip. Present on steps 1–6 (Username through Pace). Absent on Welcome and Reveal.

- Position: `absolute`, `top: 54`, full-width
- Back button: 38×38 px circle, `--onb-elevated` + glass shadow, `chevron.left` icon 17 px
- Step counter: `--font-mono`, 11 px, uppercase, letter-spacing `0.12em`; active step bold `--onb-text`, "of 6" in `--onb-text-sec`
- Progress strip: 6 segments, 3 px height, radius 999, `gap: 4`, padding `14px 20px 0`; filled = `--onb-accent`; unfilled = `--onb-tint`; fill transition: 360 ms `AppMotion.ease`

### `OnbNumericRow` — `source/screens/OnboardingScreen.jsx:931`

Labelled large numeric input used in Body (height / weight) and Pace (target weight) steps.

- Row padding: `18px 18px`
- Label: 13 px, weight 500, uppercase, letter-spacing `0.04em`, color `--onb-text-sec`
- Input wrapper (focused): background `--onb-tint`, radius 10 px, padding `4px 10px`; transition 220 ms ease
- Input font: `--font-rounded`, 44 px, weight 700, letter-spacing -0.9 px, caret color `--onb-accent`
- Unit label: 14 px, weight 500, color `--onb-text-sec`

### `OnbUsernamePill` — `source/screens/OnboardingScreen.jsx:571`

5-state availability indicator. Hidden when `status === 'empty'`.

- Whole pill animation: `onb-fade-up` 280 ms `AppMotion.standard`, keyed by `status` so each state remounts
- Indicator dot: 8×8 px, radius 999, box-shadow `0 0 0 4px rgba(…, 0.22)` glow ring
- Label font: 12.5 px, weight 500, letter-spacing -0.08 px, color matches indicator

| State | Dot color | Label |
|---|---|---|
| `available` | `--onb-positive` (`#34A853` / `#4ec56a`) | "Available" |
| `taken` | `--onb-negative` (`#c4503a` / `#d97564`) | "Already taken" |
| `checking` | `--onb-text-ter` | "Checking…" + `onb-pulse` loop |
| `short` | `--onb-warn` (`#b08a5a` / `#cda87a`) | "Too short" |
| `invalid` | `--onb-negative` | "Start with a letter" |

### `OnbPaceSlider` — inline in `OnbPace`, `source/screens/OnboardingScreen.jsx:1229`

Segmented stop slider for Pace step.

- Track height: 3 px, radius 999, background `--onb-tint`
- Fill bar: height 3 px, radius 999, background `--onb-accent`; `left: 9px`; width `calc((100% - 18px) * fillPct / 100)`; transition width 320 ms `AppMotion.standard`
- Dots: 18×18 px, radius 999; active dot at `scale(1.0)`, non-active at `scale(0.55)`; filled (at or before active) = `--onb-accent`; unfilled = `--onb-tint-strong`; transition `background 220ms ease, transform 220ms ease`
- Thumb: 26×26 px circle, `background: #fff`, `box-shadow: 0 2px 6px rgba(0,0,0,0.18), 0 0 0 0.5px rgba(0,0,0,0.06)`, `pointer-events: none`; `left: calc(9px + (100% - 18px) * fillPct / 100)`, `translate(-50%, -50%)`; transition `left 320ms AppMotion.standard`
- Number labels: 11 px, `--onb-text-sec`; active = weight 600, `--onb-text`; transition 220 ms ease
- Active stop label (top-right): 13 px, weight 600, `--onb-accent`; remounts with `onb-fade-up` 220 ms on change
- Description chip: `--onb-tint` background, radius 14 px, padding `12px 14px`; 12.5 px, `--onb-text`; remounts with `onb-fade-up` 240 ms on change
- Source: `OnboardingScreen.jsx:1229-1298`

### `OnbYearWheel` — `source/screens/OnboardingScreen.jsx:726`

iOS-style scroll wheel year picker modal.

- Backdrop: `rgba(10,10,15,0.36)` + `blur(8px)`; `onb-backdrop-in/out` 220 ms ease
- Sheet body: `--onb-bg` background, `border-top-left-radius: 28, border-top-right-radius: 28`, `box-shadow: 0 -20px 60px rgba(0,0,0,0.30) + inset 1px 1px 0 --onb-border`; `onb-sheet-in/out` 280–320 ms
- Grabber: 38×5 px, radius 999, `--onb-tint-strong`, margin `0 auto 14px`
- Header: `[Cancel · "Year you were born" · Done]`; Cancel = `--font-text` 15 px weight 500 `--onb-text-sec`; Done = 15 px weight 600 `--onb-accent`
- Wheel item height: 44 px (`ONB_WHEEL_ITEM_H`)
- Visible rows: 5 (`ONB_WHEEL_VISIBLE`)
- Center selection band: `--onb-tint` background, radius 12 px, `16px` inset each side, height 44 px
- Fade mask: `linear-gradient(to bottom, transparent 0%, black 22%, black 78%, transparent 100%)`
- Item font: `--font-rounded`; center = 28 px weight 700 `--onb-text` opacity 1; others = 22 px weight 500 `--onb-text-sec` opacity 0.85
- Item transition: `font-size 160ms ease, color 160ms ease, opacity 160ms ease, font-weight 160ms ease`
- Snap: `scroll-snap-type: y mandatory`, `scrollSnapAlign: center`; settle snap 120 ms after last scroll event via `scrollTo({behavior:'smooth'})`
- Range: year `1940` to `currentYear - 13`

### `HeroCard` — `source/screens/AnalyticsScreen.jsx:277`

Main dashboard card containing the MorphingRing and remaining kcal metric.

- Container: `BentoTile` padding 20 px, `position: relative`
- "Details" button: absolute `top: 12, right: 12`; `--bg-tint` idle / `--bg-tint-strong` active; radius 999; `padding: 6px 10px 6px 12px`; font 12 px weight 600; `--text-secondary`; chevron rotates 0↔180° via 280 ms `AppMotion.ease`
- Ring + metric row: `gap: 18`, `MorphingRing` size 128 px beside remaining metric
- "Remaining" label: 13 px weight 500 uppercase letter-spacing 0.4 px, `--text-secondary`
- Remaining value: `--font-rounded` 36 px weight 700 letter-spacing -0.6 px, `--text-primary`; unit "kcal" 16 px weight 500 `--text-secondary` margin-left 6 px
- Sub-line: 13 px `--text-secondary`; "N eaten of N goal"
- Macro detail panel: grid 3 columns, gap 12, margin-top 16, border-top `0.5px solid --separator`, padding-top 14; reveal via `grid-template-rows: 0fr↔1fr` 360 ms `AppMotion.ease` + inner opacity 240 ms ease 100 ms delay + translateY 320 ms `AppMotion.ease` 80 ms delay

### `MorphingRing` — `source/screens/AnalyticsScreen.jsx:425`

SVG ring that morphs between collapsed (1 thick kcal ring) and expanded (4 thin concentric rings).

See "Macro ring geometry" section below for exact numeric values.

- Transition shorthand `tr` applied to all `<circle>` elements: `r 420ms AppMotion.ease, stroke-width 420ms AppMotion.ease, stroke-dashoffset 540ms AppMotion.overshoot, opacity 280ms ease`
- Ring colors: outer = `--accent-calories` on `--ring-tint-calories` track; protein = `--accent-protein` on `--ring-tint-protein`; fat = `--accent-fat` on `--ring-tint-fat`; carbs (inner) = `--accent-carbs` on `--ring-tint-carbs`
- All rings start at `-90°` rotation (`rotate(-90 cx cy)`) so the fill arc begins at 12 o'clock
- Source: `AnalyticsScreen.jsx:425-508`

### `MacroDetail` — `source/screens/AnalyticsScreen.jsx:373`

Per-macro label + "N of N g" text + progress bar inside the HeroCard expanded panel.

- Dot: 8×8 px circle, macro color
- Label: 11 px weight 600 uppercase letter-spacing 0.4 px, `--text-secondary`
- Value: `--font-rounded` 17 px weight 700 letter-spacing -0.4 px, `--text-primary`; "of N g" suffix 12 px weight 500 `--text-secondary`
- Progress bar: height 4 px, radius 999, track `--bg-tint`, fill = macro color; fill width transition 540 ms `AppMotion.overshoot`

### `MealSection` — `source/screens/AnalyticsScreen.jsx:836`

Collapsible meal section.

- Outer padding: `20px 16px 0`
- Header: `BentoTile` padding 0; section name h2 = `--font-display` 22 px weight 700; chevron rotates 0↔-90° via 280 ms `AppMotion.ease`; kcal total = `--font-rounded` 17 px weight 700
- Top row (always visible): `padding: 13px 16px`; item count = 15 px `--text-secondary`; "Add" link = `--text-link` 15 px weight 500 with `plus.circle` icon 17 px
- Expand/collapse body: `grid-template-rows: 0fr↔1fr` 360 ms `AppMotion.ease` + inner opacity 240 ms ease 80 ms delay + translateY(-4px→0) 320 ms `AppMotion.ease` 60 ms delay

### `ListGroup` — `source/components/Primitives.jsx:214`

SwiftUI inset-grouped list wrapper.

- Header: 13 px weight 500 letter-spacing 0.5 px uppercase, `--text-secondary`, padding `0 16px 6px`
- Inner card: `GlassCard` padding 0, radius 14 px, `overflow: hidden`
- Row separator: `0.5px solid --separator`
- Footer: 13 px `--text-secondary`, padding `6px 16px 0`, line-height 1.4

### `ListRow` — `source/components/Primitives.jsx:245`

Single row in `ListGroup`.

- Min height: 44 px, padding `10px 16px`, gap 12
- Leading icon badge: 28×28 px, radius 7 px, `--accent-system` or `leadingTint`, white icon 17 px
- Label: 17 px `--text-primary`, letter-spacing -0.43 px
- Detail: 17 px `--text-secondary`, tabular-nums
- Chevron: `chevron.right` 14 px `--text-tertiary`

### `Toggle` — `source/components/Primitives.jsx:285`

iOS-style switch.

- Size: 51×31 px, radius 999
- Track: `--accent-carbs` (on) / `--bg-tint-strong` (off); transition 200 ms ease
- Thumb: 27×27 px circle `#FFFFFF`; `left: 22` (on) / `left: 2` (off); `box-shadow: 0 2px 4px rgba(0,0,0,0.15), 0 0 0 0.5px rgba(0,0,0,0.04)`; transition `left 200ms ease`

### `LargeTitle` — `source/components/Primitives.jsx:309`

Section title row.

- Padding: `6px 16px 8px`
- h1: `--font-display` 34 px weight 700 letter-spacing 0.37 px line-height 1.1, `--text-primary`
- Optional trailing `right` slot

### `Sheet` (AddFoodSheet) — `source/screens/AddFoodSheet.jsx:433`

Bottom sheet modal.

- Backdrop: `rgba(0,0,0,0.25)`, `cal-fade-in` 200 ms ease; exit: `opacity→0` 240 ms ease
- Sheet body: height 92%, `border-radius: 28px 28px 0 0`; background `--bg-elevated`; `backdropFilter: blur(60px) saturate(200%)` (`--filter-glass-strong`); enter: `cal-sheet-up` 280 ms `AppMotion.standard`; exit: `cal-sheet-down` 260 ms `AppMotion.standard`
- Grabber: 36×5 px radius 999, `--text-tertiary`; padding `6px 0 0`

### `SheetHeader` — `source/screens/AddFoodSheet.jsx:402`

`[Cancel · title · Done]` row inside sheets.

- Height: 44 px, padding `0 8px`
- Cancel: `--text-link` 17 px weight 400
- Title: centered, `--font-text` 17 px weight 600 letter-spacing -0.43 px, `--text-primary`
- Done: `--text-link` 17 px weight 600

### `ActionChip` — `source/screens/AddFoodSheet.jsx:125`

Scan / Quick chips in AddFoodSheet.

- Container: `GlassCard` radius 14 px, padding 0
- Button padding: `12px 8px`
- Icon container: 36×36 px, radius 10, tinted background `{tint}20`
- Icon: 22 px, tinted color
- Label: `--font-text` 13 px weight 500, `--text-primary`

### `WellbeingCard` — `source/screens/AnalyticsScreen.jsx:746`

Daily well-being selector.

- Container: `BentoTile` padding 0
- Idle header: icon-tile 40×40 px radius 10, `face.smiling` 22 px `--accent-system`; title 16 px weight 600 letter-spacing -0.32 px; subtitle 13 px `--text-secondary`
- Chip grid: `repeat(3,1fr)` gap 8, padding `0 12px 14px`; each chip: `--bg-tint` radius 12, padding `12px 6px`

---

## Macro ring geometry

Source: `source/screens/AnalyticsScreen.jsx:425-508`. The `MorphingRing` component at `size = 128` (the value passed from `HeroCard`). `cx = cy = 64`.

### Collapsed state (single kcal-only ring)

| Token | Value | Derivation | Source line |
|---|---|---|---|
| `ring.stroke.kcalOnly` | 22 px | `tCol = 22` | `AnalyticsScreen.jsx:437` |
| `ring.radius.kcalOnly` | ~53 px | `r0_col = cx - tCol/2 - 2 = 64 - 11 - 2 = 51` | `AnalyticsScreen.jsx:438` |
| `ring.radius.proteinCollapsed` | ~31.6 px | `r0_col * 0.62 ≈ 31.6` | `AnalyticsScreen.jsx:439` |
| `ring.radius.fatCollapsed` | ~21.4 px | `r0_col * 0.42 ≈ 21.4` | `AnalyticsScreen.jsx:440` |
| `ring.radius.carbsCollapsed` | ~11.2 px | `r0_col * 0.22 ≈ 11.2` | `AnalyticsScreen.jsx:441` |
| `ring.stroke.macroCollapsed` | 0 px | `t1 = t2 = t3 = 0` when collapsed | `AnalyticsScreen.jsx:445-447` |

### Expanded state (4 thin concentric rings)

| Token | Value | Derivation | Source line |
|---|---|---|---|
| `ring.stroke.expanded` | 8 px each | `tEx = 8` | `AnalyticsScreen.jsx:429` |
| `ring.gap` | 3 px | `gap = 3` (between ring edges) | `AnalyticsScreen.jsx:430` |
| `ring.radius.kcalExpanded` | ~54 px | `r0_ex = cx - tEx/2 - 2 = 64 - 4 - 2 = 58`; centre of stroke = 58 | `AnalyticsScreen.jsx:431` |
| `ring.radius.proteinExpanded` | ~47 px | `r1_ex = r0_ex - tEx - gap = 58 - 8 - 3 = 47` | `AnalyticsScreen.jsx:432` |
| `ring.radius.fatExpanded` | ~36 px | `r2_ex = r1_ex - tEx - gap = 47 - 8 - 3 = 36` | `AnalyticsScreen.jsx:433` |
| `ring.radius.carbsExpanded` | ~25 px | `r3_ex = r2_ex - tEx - gap = 36 - 8 - 3 = 25` | `AnalyticsScreen.jsx:434` |

### Centre label safe zone

The innermost ring in expanded mode has `r3_ex = 25` and `tEx = 8`, meaning the inner edge of the carbs ring sits at `25 - 4 = 21 px` from the centre. The current `MorphingRing` does not render a centre label — only the side "Remaining" metric is shown. If a centre label is added, restrict it to `< 42 px` diameter (i.e., `< 21 px` radius from centre).

### Per-macro ring opacity densities

Macro rings (protein, fat, carbs) have `opacity: expanded ? 1 : 0` applied via the SVG `style` attribute — fully hidden in collapsed state, fully visible in expanded state. The kcal ring is always opacity 1 in both states. Opacity transition: 280 ms ease.

### `CompactMacroRing` geometry (for other surfaces)

Source: `AnalyticsScreen.jsx:517-553`. Uses 3 rings (protein/fat/carbs only, no kcal outer ring).

| Token | Value | Source line |
|---|---|---|
| `ring.stroke.compact` | 11 px (`thickness`) | `AnalyticsScreen.jsx:518` |
| `ring.gap.compact` | 4 px (`ringGap`) | `AnalyticsScreen.jsx:519` |
| `ring.radius.outerCompact` | `cx - 11/2 - 2 = 52.5` at size 120 | `AnalyticsScreen.jsx:521` |
| `ring.radius.middleCompact` | `outerR - 11 - 4 = 37.5` | `AnalyticsScreen.jsx:522` |
| `ring.radius.innerCompact` | `middleR - 11 - 4 = 22.5` | `AnalyticsScreen.jsx:523` |
| `ring.stroke.compact.dashoffset transition` | 600 ms `AppMotion.overshoot` | `AnalyticsScreen.jsx:547` |

### `MacroRing` (Primitives) geometry

Source: `Primitives.jsx:112-143`. Three rings (P/F/C), `size = 120`, `thickness = 11`.

| Ring | Radius | Tint |
|---|---|---|
| Protein (outer) | `cx - 11/2 - 4 = 52` | `rgba(255,59,48,0.22)` |
| Fat (middle) | `cx - 11*1.5 - 8 = 41.5` | `rgba(255,204,0,0.25)` |
| Carbs (inner) | `cx - 11*2.5 - 12 = 31` | `rgba(52,199,89,0.25)` |

Note: `MacroRing` in `Primitives.jsx` uses the raw iOS system accent colors for tints (hardcoded rgba, not `--ring-tint-*` tokens). The `CompactMacroRing` and `MorphingRing` in `AnalyticsScreen.jsx` use `--ring-tint-*` tokens from `palette-wellness.css`.

---

## Screen anatomies

### Welcome — `OnboardingScreen.jsx` `OnbWelcome` (line 425)

No `OnbHeader` (no back button, no progress strip). Full-height flex column.

1. **Eyebrow row** — brand dot (7×7 px, color `#8f917c` / olive-grey, glow `0 0 0 3px rgba(143,145,124,0.18)`, `onb-pop` 420 ms) + "Caloriest" text (`--font-mono` 11 px uppercase letter-spacing `0.16em`, `--onb-text-sec`)
2. **h1** — "Track what you eat. Honestly" — `--font-display` 38 px weight 700 letter-spacing -0.8 px line-height 1.08, `--onb-text`; `max-width: balance`
3. **Subhead** — "A calm space for your daily numbers" — 17 px line-height 1.4, `--onb-text-sec`, letter-spacing -0.24 px, `max-width: 28ch`
4. **CTA** — "Continue with Google" — glass pill 56 px, `--onb-elevated` + blur, `inset` border shadows; leading "G" badge 22 px circle

### Username — `OnboardingScreen.jsx` `OnbUsername` (line 487)

`OnbHeader` (step 1 of 6, progress 1/6 filled).

1. **OnbHead** — "Pick a username" (title 28 px) + "This is how friends find you when they share meals" (sub 15 px)
2. **OnbBento** — username text input (22 px weight 600 `--font-display`, placeholder "username") + `OnbUsernamePill` (right-aligned)
3. **Help text** — "3–20 chars · lowercase letters, digits, underscore" (12 px `--onb-text-sec`) + "Can be changed later" (bold `--onb-text`)
4. **OnbWhy** — privacy info note
5. **OnbCta** — "Continue" (disabled unless `status === 'available'`)

### About — `OnboardingScreen.jsx` `OnbAbout` (line 608)

`OnbHeader` (step 2 of 6, progress 2/6 filled).

1. **OnbHead** — "A little about you" (title) + "Two numbers that anchor your baseline" (sub)
2. **OnbBento Sex** — label row "SEX" (11 px uppercase) + `OnbSexSeg` [Male | Female | Other] with sliding thumb
3. **OnbBento Year** — "YEAR YOU WERE BORN" label row + "Tap to pick" affordance with `chevron.down`; year display 48 px `--font-rounded`; age computed aside ("age {N}")
4. **OnbWhy** — footnote about BMR tuning
5. **OnbCta** — "Continue"
6. **(modal) OnbYearWheel** — backdrop + sheet; range 1940 to `currentYear - 13`; 44 px rows; 5 visible; fade mask; center selection band

### Body — `OnboardingScreen.jsx` `OnbBody` (line 896)

`OnbHeader` (step 3 of 6, progress 3/6 filled).

1. **OnbHead** — "Height and current weight" + "Both feed your baseline — today's weight is your first log"
2. **OnbBento** — two `OnbNumericRow` instances separated by `0.5px` hairline:
   - Height (cm) — range 120–220, step 1, precision 0
   - Weight today (kg) — range 30–220, step 0.1, precision 1
3. **OnbWhy** — note about updating values later
4. **OnbCta** — "Continue"

### Activity — `OnboardingScreen.jsx` `OnbActivity` (line 999)

`OnbHeader` (step 4 of 6, progress 4/6 filled).

1. **OnbHead** — "How active is a normal day?" + "Pick the line that fits more days than not"
2. **OnbBento** — 5 radio rows separated by `0.5px` hairlines:
   - Sedentary · "Office job, mostly sitting" · ×1.2
   - Light · "Standing or walking part of the day" · ×1.375
   - Moderate · "Walks daily, 2–3 workouts a week" · ×1.55 (default)
   - Active · "Manual work or 4–5 workouts a week" · ×1.725
   - Very active · "Heavy training or athletic job" · ×1.9
   - Each row: 22×22 px radio circle (border 1.5 px; filled accent when active); name 15.5 px weight 600; description 12.5 px `--onb-text-sec`; multiplier `--font-rounded` 12.5 px weight 600
3. **OnbWhy** — TDEE multiplier footnote
4. **OnbCta** — "Continue"

### Goal — `OnboardingScreen.jsx` `OnbGoal` (line 1068)

`OnbHeader` (step 5 of 6, progress 5/6 filled).

1. **OnbHead** — "What are you here for?" + "Pick the direction — we'll keep it gentle"
2. **Three OnbBento goal cards** (`gap: 10`, `marginTop: 14`):
   - Lose weight (icon `arrow.down`) — "A small daily deficit. We'll show pace next"
   - Maintain (icon `minus`) — "Eat to your baseline. Skip the pace step" — tapping this causes the forward skip to Reveal
   - Gain weight (icon `arrow.up`) — "A small daily surplus. We'll show pace next"
   - Icon tile: 40×40 px radius 12; active = `--onb-accent` bg, white icon; idle = `--onb-tint` bg, `--onb-text-sec` icon; transition 220 ms ease
   - Name: 17 px weight 600; description: 13 px `--onb-text-sec`; trailing `chevron.right` 14 px
3. **OnbWhy** — "Maintain skips the next step"
4. **OnbCta** — "Continue"

### Pace — `OnboardingScreen.jsx` `OnbPace` (line 1151)

`OnbHeader` (step 6 of 6, progress 6/6 filled). Scale selected from `data.goal`.

**PACE_OPTIONS_GAIN current stops (as of this regeneration — 3 stops, max 0.30 kg/wk):**

| v | Label | Description |
|---|---|---|
| 0.15 | Lean Bulk | "Prioritises muscle growth while minimising fat gain." |
| 0.25 | Steady | "Recommended pace for consistent muscle and weight gain." |
| 0.30 | Faster — more fat gain | "Approaching the ceiling for natural lifters. Expect noticeable fat gain alongside muscle." |

Source: `OnboardingScreen.jsx:1145-1149`. Gain ceiling is 0.30 kg/wk per the Iraki 2019 / Aragon / Helms / McDonald / Ribeiro 2023 comment at lines 1126-1137. Any reference to 0.50 as a gain stop is stale and must be treated as a defect.

**PACE_OPTIONS_LOSE stops (4 stops):**

| v | Label | Description |
|---|---|---|
| 0.25 | Gentle | "A comfortable pace with minimal restrictions. Preserves muscle well." |
| 0.50 | Optimal | "The golden standard — steady progress without severe hunger." |
| 0.75 | Intensive | "Noticeable restrictions. Best for higher starting weights." |
| 1.00 | Aggressive | "A challenging pace. Not for long-term use or low body fat." |

Source: `OnboardingScreen.jsx:1139-1143`.

**Screen regions (top to bottom):**

1. **OnbHead** — "Where to, and how fast?" + "Both honest — and adjustable later"
2. **OnbBento target weight** — `OnbNumericRow` "Target weight" (kg, 30–220, step 0.1, precision 1) + delta chip "{±}{Δ} kg from today" (12.5 px `--onb-accent` weight 600)
3. **OnbBento pace slider** —
   - Header row: "WEEKLY PACE" eyebrow (11 px uppercase) + big pace value (28 px `--font-rounded` weight 700) + active stop label top-right (13 px weight 600 `--onb-accent`, `onb-fade-up` on change)
   - Track + fill + dots + thumb (see `OnbPaceSlider` component above)
   - Number labels under dots (11 px; active bolded and `--onb-text`)
   - Description chip (`--onb-tint` bg radius 14; 12.5 px; `onb-fade-up` 240 ms on change)
   - Summary row: "About {N} weeks at this pace" + "~{±dailyKcal} kcal/day"
4. **OnbWhy** — "Pace × 7,700 kcal/kg = the daily surplus/deficit"
5. **OnbCta** — "Continue"

### Reveal — `OnboardingScreen.jsx` `OnbReveal` (line 1323)

No `OnbHeader`, no progress strip. Back chevron only (top-left, 38×38 px glass circle, `goBack()` returns to Pace or Goal if maintain).

1. **Eyebrow** — "YOUR DAILY TARGET" — 11 px weight 600 letter-spacing 0.10em uppercase, `--onb-text-sec`
2. **Hero kcal** — `--font-rounded` 88 px weight 700 letter-spacing -3 px line-height 0.95; `onb-rise` 540 ms `AppMotion.standard` on mount; paired with "kcal" unit 22 px weight 500 `--onb-text-sec`
3. **Sub-line** — "to {lose/gain/maintain} at {activity} activity" — 15 px letter-spacing -0.24 px; pace/goal phrase in bold `--onb-text`
4. **Formula chip** — `--onb-tint` bg radius 16; `ƒ` glyph 26×26 circle `--onb-tint-strong`; "Mifflin–St Jeor × your activity × your pace" 13 px `--onb-text-sec`
5. **Macro line** — "Protein {P}g · Fat {F}g · Carbs {C}g" — 13 px `--onb-text-sec`; values in bold `--onb-text`; dots in `--onb-text-ter`
6. **OnbCta** — "Start tracking" — triggers the atomic Firestore batch write (§5.4 of CLAUDE.md)

### Calories tab — `source/screens/AnalyticsScreen.jsx`

Scrollable content, `padding: 0 0 140px` (tab bar clearance).

1. **Title row** — date h1 (`--font-display` 30 px weight 700) + `chevron.down` pill (28×28 px `--bg-tint` / `--bg-tint-strong`); tap toggles calendar disclosure; chevron rotates 0↔180° 280 ms `AppMotion.ease`; padding `6px 16px 8px`
2. **Calendar disclosure** — `grid-template-rows: 0fr↔1fr` 360 ms `AppMotion.ease`; inner: opacity 220 ms ease 60 ms delay, translateY(-6px→0) 280 ms `AppMotion.ease` 40 ms delay
3. **WeekNav** (inside disclosure, `BentoTile` padding 12) —
   - Grid: `auto 1fr auto`; prev/next arrows 32×32 px `--bg-tint` circles
   - DOW header row: Mon–Sun 3-letter labels, 11 px weight 600 `--text-secondary` letter-spacing 0.4 px
   - Day strip: 7 columns; date number `--font-rounded` 22 px; selected = weight 700 `--accent-system`; idle = weight 500 `--text-primary`; color/weight transition 200 ms ease; today indicator: 4×4 px `--accent-system` dot below the number; animated slide `wknav-slide-fwd/bwd` 320 ms `AppMotion.standard` on week change
4. **HeroCard** — `BentoTile` padding 20 (see HeroCard component above)
5. **MorphingRing** — 128×128 px SVG inside HeroCard (see MorphingRing + ring geometry)
6. **MacroDetail panel** — 3 columns, reveals below the ring when "Details" tapped (see MacroDetail)
7. **MealSection × 4** — Breakfast / Lunch / Dinner / Snacks; each is `BentoTile` with collapsible food rows (see MealSection)
8. **TabBar** — `CaloriestTabBar` inline in `App.jsx`; tabs: Calories (`flame` / `flame.fill`) and Profile (`person.crop.circle`)

Note: WeeklyBarChart, WeightLineChart, and WellbeingCard exist in the source but are described in HANDOFF.md §4 as on the Insights tab (not the current 2-tab build). They may be included in a future screen; their component anatomy is documented above.

### Profile tab — `source/screens/ProfileScreen.jsx`

Scrollable, `padding: 0 0 140px`.

1. **LargeTitle** — "Profile" (`--font-display` 34 px weight 700 letter-spacing 0.37 px)
2. **Identity GlassCard** — `padding: 20px 16px 16px`
   - Avatar: 64×64 px circle; background `linear-gradient(135deg, rgba(185,199,224,0.92), rgba(235,219,211,0.92))` (Penna Blue → French Porcelain porcelain warm); initials font `--font-display` 22 px weight 700 letter-spacing -0.4 px `--text-primary`
   - Name: `--font-display` 20 px weight 700 letter-spacing -0.3 px `--text-primary`
   - Username: 14 px `--text-secondary` letter-spacing -0.08 px margin-top 2 px
3. **ListGroup "Appearance"** — single row with `SegmentedControl [Light | Dark]` (padding `12px 16px`)
4. **ListGroup (unlabelled)** — single row "Sign out" — centered, 17 px weight 600 letter-spacing -0.43 px, color `#FF3B30`; pressed: opacity 0.6 via `onMouseDown/Up/Leave`, 140 ms ease; haptic `impact.heavy` then `notification.warning`

### AddFoodSheet — `source/screens/AddFoodSheet.jsx`

Presented as a `Sheet` (92% height). Three sub-modes; back-navigation reverts mode.

**Search mode (default):**

1. **Sheet grabber** — 36×5 px `--text-tertiary` pill at top
2. **SheetHeader** — `[Cancel · "Add to {Meal}" · Done]`
3. **Search row** — `--bg-tint` container radius 12, height 40; `magnifyingglass` icon 18 px; text input `--font-text` 17 px; `×` clear button when query non-empty; Search button: active = `--accent-system` bg white text, disabled = `--bg-tint-strong` bg `--text-secondary` text; radius 999; **no search-as-you-type**
4. **Action chips row** — 2-column grid, gap 10:
   - Scan chip — `barcode.viewfinder` icon 22 px, tint `--accent-system`
   - Quick chip — `bolt.fill` icon 22 px, tint `--accent-warn`
5. **SegmentedControl** — `[Library | Recent | Favorites]`; padding `0 16px 12px`
6. **Results** — `GlassCard` padding 0; `FoodRow` per result, `0.5px --separator` row dividers; empty state "No matches." 15 px centered

**Scan mode (`ScannerView`):**

1. Full-bleed black `#000` with `cal-fade-in` 200 ms
2. Top chrome: Back pill (`chevron.left` + "Back") + "Scan Barcode" title + torch `bolt.fill` button; all `rgba(255,255,255,0.18)` + `blur(20px)` glass
3. Viewfinder frame: 270×160 px, centered at 38% top; `ScannerCorners` (26×26 px corner brackets, 3 px white, radius 8)
4. Sweep line: 1 px height, `--accent-system` gradient glow, `scan-sweep` 1500 ms ease-in-out infinite (loops top↔bottom)
5. On detect: result card bottom `110px`; `cal-fade-in` 220 ms; `GlassCard` `rgba(40,40,42,0.85)` dark; food thumb + name + macros + `[Cancel | Log to Diary]` buttons

**Quick Add mode (`QuickAddView`):**

1. **Header** — `[Back · "Quick Add" · Save]`; Save disabled until `kcal > 0 && name.trim().length > 0`
2. **Calorie card** — `GlassCard` padding 20; label "{Meal} · Calories" (11 px uppercase); kcal stepper: minus (44×44 `--bg-tint`) + `--font-rounded` 56 px input + plus; "kcal" label 12 px `--text-tertiary`
3. **Macros optional** — label "MACROS · OPTIONAL" (11 px uppercase); `GlassCard` with 3 `QAMacroRow`: Protein / Fat / Carbs; each row: colored dot 8 px, label 15 px, input 64 px wide `--bg-tint` radius 8 `--font-rounded` 15 px weight 600, "g" unit 13 px `--text-secondary`
4. **Name** — label "NAME"; `GlassCard` input row; `pencil` icon 17 px; text input 17 px `--font-text`
5. **CTA** — `Button` variant primary, size large, full-width; `checkmark` leading icon; "Add to {Meal}"

---

## Conflicts to resolve with user

No genuine handoff-vs-§11 conflicts were found during this extraction.

The following observation is noted for transparency (not a conflict — it is explicitly addressed in §11.2 of CLAUDE.md):

`GlassCard` in `Primitives.jsx:7` uses `backdropFilter: blur(40px) saturate(180%)` as a CSS filter applied directly to the content card element. CLAUDE.md §11.2 documents this explicitly: "GlassCard in the bundle is a `var(--bg-elevated)` surface with `blur(40px) saturate(180%)` as a filter on the surface itself, not a Liquid Glass material; map it to a custom SwiftUI surface, not `.glassEffect`." This is already resolved by spec — the ios-engineer should implement `GlassCard` as a custom SwiftUI `View` with background + blur modifier, not `.glassEffect(_:in:)`. No user action required; documented here for traceability.
