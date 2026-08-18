# Caloriest — Project Spec

*A diary you actually want to open. Track calories — in seconds.*

iOS calorie tracker: SwiftUI + Firebase (Spark plan, no server) + a self-hosted food-data proxy.

**What this file is.** The shipped code is the truth about how the app works — read it. This file holds only what the code cannot say: invariants a reader could plausibly misread, mechanics that break silently when "simplified", owner decisions, and paths already tried. Anything derivable from the source tree, `project.pbxproj`, `Package.resolved`, `.swiftlint.yml` or `git log` is deliberately absent.

**"Already tried" is evidence, not a prohibition.** Every such entry names a symptom and the commit that produced it. A better solution is always welcome — reproduce the recorded symptom first, then beat it. Don't re-run a failed attempt unchanged, and don't treat "rejected once" as closed forever.

`docs/` and `.claude/` are gitignored — the on-disk copies are authoritative. Code and docs in English; only UI strings are localised. Engineering values: minimalism, DRY, best practice. When a simpler correct implementation exists, use it.

## Standing rules

1. **The shipped app is the design reference.** New UI matches existing screens — asset-catalog color tokens, `AppMotion` curves, spacing rhythm, component idioms. The bar is "looks and feels perfect on device"; visual acceptance is the owner's manual device pass.
2. **No comments in Swift** (lint-enforced + post-write hook). Rename identifiers instead; if it still needs prose, it belongs here.
3. **No SwiftUI Previews** (lint-enforced) — they crash without hand-mocked DI in this Firebase-heavy tree, and agents never see the canvas.
4. **Honest numbers.** Never guess cook-loss or photo macros. Missing food data renders `—`, never `0`; empty day aggregates deliberately render `0`. A proxy `found:false` offers manual add — never a 0-kcal row.
5. **No accessibility scaffolding.** VoiceOver is out of scope (owner, 2026-07-27); all 66 `accessibility*` uses were stripped and have no consumer (there are no UI tests). `@Environment(\.accessibilityReduceMotion)` stays — it changes what the app actually does.

## Data model

```
users/{uid}                displayName · profileComplete · timestamps
  /private/profile         sex · dateOfBirth · heightCm · activity · goal · targetKg? · deficitPct? · macroSplit · manualDailyKcal? · manualMacrosG?
  /diary/{id}              day "YYYY-MM-DD" · meal · foodId? · grams · cachedMacros · denormalised name/brand/emoji/imageURL/isLiquid
  /weights/{YYYY-MM-DD}    kg
  /foods/{id}              name · brand? · barcode? · slug? · per100g · defaultServingG? · isLiquid? · emoji? · imageURL? · source
  /dishes/{id}             recipes — full shape in docs/features/recipes.md
  /ingredients/{id}        ingredient history; recents by lastUsedAt desc, limit 50
```

Firestore Security Rules (`firebase/firestore.rules`) are the entire authorisation layer — everything owner-only; `users/{uid}` create requires `auth.uid == uid`, update keys limited to `displayName/profileComplete/updatedAt`, owner-delete intentional (GDPR purge). Cross-user and public-read paths were deliberately removed; reintroducing one needs an ADR.

## Wire invariants — where a careful reader would still guess wrong

- Meal slots are `breakfast|lunch|dinner|other`. The 4th is **`"other"` on the wire** but labelled "Snacks" in UI; legacy `"snack"` decodes to `.other`.
- `FoodSource` (`userCreated|zakaz|silpo|off|gemini`) decodes strictly, no catch-all — a new server source ships with its client case in the same release. Always threaded from the proxy response or pick provenance, never hardcoded.
- `paceFraction` is the draft source of truth; only `deficitPct = ±paceFraction` persists. kg/week is always derived live (`PaceKcal`), never stored.
- `manualDailyKcal`/`manualMacrosG` take read-path precedence over the computed target and never touch `goal`/`deficitPct`; `macroSplit` is co-written from the grams.
- `day` strings come from `AppCalendar.shared` (one Monday-first ISO-8601 calendar) + `TimeZone.current`. Never `Calendar.current` (lint-enforced); never store an instant.
- `cachedMacros` **freeze at write** — editing a Food never rewrites past entries. Sole exception: name/brand edits propagate to the Food and every diary entry with that `foodId` in one chunked `WriteBatch` (≤450 ops). Deleting a Food leaves diary history untouched by design.
- `defaultServingG` is the product's TRUE portion; the grams prefill (last-logged amount) is the separate in-memory `SelectedFood.lastLoggedGrams` — never write one into the other (they shared one slot pre-2026-08-18 and the conflation is the bug this line exists to prevent). An untouched portion field never persists: a stored out-of-range serving (e.g. 1500) must survive a plain open→Add/Save unchanged. Clearing persists `FieldValue.delete()`, never 0; stored values ≤0 read as "no portion". Portion metadata writes are post-commit, single-doc, best-effort (`.error` log) — they never join, fail, or block the diary batch, and there is no diary fan-out (name/brand stays the sole exception).
- Persisted `imageURL` is always the stable proxy form `/v1/image/{slug}`; direct retailer URLs are display-only. `/v1/image` is immutable — reprocessed pixels need a new slug.
- `@ServerTimestamp` holds a cache sentinel until the server roundtrips — sort by `updatedAt`, never read `createdAt` on the path that just wrote.
- Barcodes are stored as **GTIN-14**. `Domain/BarcodeFormat.gtin14` zero-pads every scan before dedupe and lookup — a raw EAN-13 would never match the library.
- `Sex.preferNotToSay` is the raw value; BMR uses the male/female midpoint. Metric-only until a units design lands.

## Load-bearing mechanics — "simplify" these and something breaks

The 20-entry trap catalog behind these lives in skill `caloriest-swiftui-pitfalls` (symptom → root cause → the primitive that worked → commit). Read the matching entry before reaching for a canonical-looking SwiftUI answer in one of those areas.

- **Numeric focus engine** (`Views/Components/NumericTextField.swift` over `Domain/NumericSanitizer`; chips use `NumericChipField`). Caret jumps to end only on focus acquisition. First-responder changes go through the async coalesced reconciler: calling `becomeFirstResponder`/`resignFirstResponder` synchronously inside `updateUIView`, or moving focus via `.onTapGesture`→focus-state round-trips, breaks the iOS 17+ RTI input session and **freezes the keyboard**. Track focus with `@State`, never `@FocusState`. `onCommit` stays synchronous in `textFieldDidEndEditing` (clamp ordering depends on it). Placeholders carry an explicit `NSParagraphStyle` and live in `CaretEndTextField.idlePlaceholder` — the live `attributedPlaceholder` is cleared while first responder, because UIKit anchors the caret to the *start of the placeholder line*. Caps: ingredient g ≤9999, cooked weight ≤99999, portion g ≤999, custom kcal ≤9999, custom macro ≤999; display via `MacroFormat.oneDecimal`.
- **Portion UI: mount on committed, display live** (`committedPortionGrams`/`committedPortion` change only in `commitPortionText` and `loadPortion`, never in `setPortionText`): whether the chips row EXISTS keys off the committed value — mounting on keystrokes inserts the row under the user's finger — but the SET PORTION label and 0.5×/2× math show `livePortion ?? committed` (owner, 2026-08-19: typing must mirror instantly; WYSIWYG — a multiplier tap acts on exactly the number displayed). Per-keystroke updates are plain re-renders: nothing animates keyed on the live value (pitfall 20). Persistence reads the live parse (`dismissKeyboard()` runs `textFieldDidEndEditing` synchronously before the commit `Task`) and runs as a fire-and-forget `portionPersistTask` capturing plain values + the repository, never `self` — it must never block sheet dismissal (the awaited version device-passed as a save lag) and must survive VM dealloc; tests synchronize on the task, so removing the seam makes 14+ tests racy.
- **Sign-out order is non-negotiable:** 1) every Firestore listener detaches (the signed-in subtree unmounts; `AsyncStream`s end via `onTermination`) → 2) `Auth.auth().signOut()`, the only step whose failure aborts → 3) flip auth state inside `withAnimation(_:completion:)` and await the completion (`await Task.yield()` was tried and retired — it raced the 0.5 s route animation) → 4) `terminate()` → 5) `clearPersistence()`. A `failed-precondition` at step 5 means a listener leaked — fix the teardown. Steps 4–5 are non-fatal: log `.error`, proceed to Welcome. The old "retry once then re-attach listener" defer pattern is gone; it left listeners pointed at a torn-down Firestore.
- **Property wrappers never go inside `@Observable` classes** — `@DocumentID`/`@ServerTimestamp`/`@FirestoreQuery` silently break there (`firebase-ios-sdk#11724`, closed without a fix). Views own every `@FirestoreQuery`.
- **VMs are `@Observable final nonisolated class`, never `@MainActor`** — the class-level annotation triggers a libmalloc deinit crash (`swiftlang/swift#87316`). The same `nonisolated` is load-bearing on test mocks: omitting it crashed 9 of 17 tests at deinit. Drop both when Apple ships the fix.
- **Row swipes:** plain diary rows use `RowSwipeRecognizer` (a UIKit pan overlay — it swallows hit-testing); rows containing controls use `PassthroughRowSwipeRecognizer` (pan attached to the enclosing `UIScrollView`). Picking the wrong one kills either the swipe or the row's controls. A SwiftUI `DragGesture` cannot win arbitration here — see pitfall 19.
- **Image continuity at remote pick:** `FoodImagePipeline.bridgeCache` copies the already-displayed retailer image onto the proxy-URL cache key and warms it, so the picked row never re-skeletons. Photo-chip loading fill is `photoChipBackground` (white) under a plain circular spinner (`photoChipSpinner` gray) — shimmer-on-white was tried twice and never read as loading (owner, 2026-08-18; pitfall 21). Both scanners gate the detected-card reveal behind `imageWarmer.warm` so the card appears assembled — the await before `.transition(to: .detected)` is load-bearing, bounded by `detectedCardDeadline` (1.0 s, owner 2026-08-19); live search warms with its own explicit 0.6 s. Fallback chain: photo → emoji → `fork.knife`. Never opacity-dim a row containing a white photo chip (it flashes gray on dark) — use `RowHighlightPressStyle`.
- **`nonisolated(unsafe)` is allowed on exactly three slots:** Repository `db`, the `ProxyAPI` shared `Session`, the shared `FoodImagePipeline`. `@unchecked Sendable` nowhere. Fix root causes instead of adding escape hatches.
- Multi-doc invariants land in ONE `WriteBatch` (atomic even offline): the Reveal onboarding commit, `materializeAndLog`, `applyIdentityEdit`, recipe save.

## Kcal math

`Domain/` only (skill: `caloriest-bmr-math` — the worked examples are the canonical test fixtures). Mifflin-St Jeor; TDEE multipliers 1.2/1.375/1.55/1.725/1.9; target = `round(tdee × (1∓pace)/10)×10`. Lose stops {10,15,20}% of TDEE, floor-filtered per user; gain {5,10,15}%, **never** floor-filtered — 15% is the physiological ceiling, not a safety floor (ADR `pace-scale-as-percent.md`). **Safety floor mandatory:** clamp to `max(NHLBI 1200♀/1500♂, 0.6×TDEE)` and always surface the clamp (toast or value snap + `.warning` haptic) — silent flooring is forbidden. Macro default 30P/30F/40C.

## Product decisions

Scope: 3 tabs (Calories · Recipes · Profile) + AddFoodSheet + 7-screen onboarding. Nothing else ships — don't pre-wire future UI; keep Domain/Models/Repository general enough to absorb it later.

- **Cold launch:** `currentUser` nil → Welcome; else listen `users/{uid}` (cache resolves synchronously); doc missing or `!profileComplete` → onboarding (always restarts at About); else Calories. No spinner ever on this path.
- **Onboarding:** Welcome → About → Body → Activity → Goal → TargetWeight → Reveal; `maintain` skips TargetWeight. No step writes — everything lives in `OnboardingDraftViewModel` until Reveal commits one atomic `WriteBatch` (retry once, then toast). `activity` starts nil with Continue disabled, deliberately: the prototype's `moderate` default was dropped so TDEE is never seeded with an assumption. Body's height is decimal so both rows share one keyboard type — a numberPad↔decimalPad swap on one screen is a known jitter source, so **one screen, at most one keyboard type**.
- **Calories tab:** empty day renders 0. Swipe-delete with a 4-s undo window (UI-only: the row is filtered locally out of the live `@FirestoreQuery`, the Firestore delete is deferred; app killed mid-window ⇒ the row returns, which beats committing a delete the user couldn't see). Row tap edits name/brand/grams; kcal/macros are read-only previews recomputed from fixed `per100g`. No data spinners on the diary path (the in-chip image spinner is the one exception); spinners only behind a 250 ms delay on live search.
- **AddFoodSheet:** multi-select cart, every pick becomes a `SelectedFood` provenance envelope; picked items float to the top of "Recently used" and return to recency order on unpick. Remote search fires **on tap only, never per keystroke** (each call hits retailers live; a seeded query auto-fires once). The Gemini section never blocks retailer results and never auto-fires — after a search it sits gated behind an explicit "Search with Gemini" CTA and `/v1/ai` runs only on that tap. Remote pick is INSTANT when the hit carries all four macros plus a parseable source (`SelectedFood` builds from the hit, pops immediately, `/v1/product` enriches in the background with the provenance slug pinned so `CartItem` identity survives the in-place replace; an all-zero product never downgrades honest hit macros). Macro-less hits keep the blocking resolve. Picks dedupe against the library by barcode, then slug — different pack sizes are distinct retail SKUs with their own EANs and legitimately coexist; never fuzzy-merge them. Long-press opens the one `FoodPreviewCard` reused on every surface; **every surface must supply ≥1 menu item**, because SwiftUI presents no context menu and no preview when `menuItems` is empty — "preview-only" rows are impossible. Commit via `FoodRepository.commitCart`, chunked ≤225 items/batch.
- **Portion (owner, 2026-08-18):** a two-line "SET PORTION / N g" chip (fill = `accent.tint`, the only accent-alpha token) leads the chips row on AmountOne/EditEntry when a portion exists — multipliers then derive from the portion; without one the legacy 0.5×/1×/2×-of-prefill row stands and EditEntry shows no chips at all. The "Portion size" edit row sits at the bottom of both screens and is the only writer of `defaultServingG`. EditEntry hides all portion UI unless the food doc actually loads (`.ready`) — an empty field over an unknown value would read as "no portion". FoodPreviewCard shows a read-only "Portion · N g" line when present. Chip label variants tried and rejected in mockups: icon-only tint, outlined ring, filled GET-style, header text-button, footer action row.
- **Recipes** (`docs/features/recipes.md`): 3-step builder; fixed vs rescaled derived from the optional cooked weight; math in `Domain/RecipeMath`; no servings field, no cook-loss guessing. Ingredients live in their own namespace and never touch `users/{uid}/foods`. Sharing = proxy token + Universal Link `/r/<token>` (ADR `recipe-sharing.md`); on import recompute totals via `RecipeMath` — never trust payload math.
- **Profile:** identity card, Light/Dark toggle, Daily-target editor (manual kcal/macros override, same safety floor, never touches `deficitPct`), Sign out, Delete account (GDPR `purgeUserData`).
- **Haptics: default silent.** Allowlist (ADR `haptics-allowlist.md`): numeric out-of-range clamp `.warning` · year-picker settle `.selection` · floor-clamp toast `.warning` · Reveal CTA `.impact(.heavy)` · Sign out / Delete account `.impact(.medium)` · scan success `.success`. Everything else silent, one haptic per trigger, via `.sensoryFeedback`; new surfaces need owner approval.
- **Design system:** the asset catalog IS the colour source of truth — every colour ships both Any and Dark appearances (never rely on the silent light fallback), and a token needs no external provenance. Add a colorset `description` only when the value itself needs explaining (an opaque bake of a translucent surface, a deliberate divergence, a gradient's stop order) — never a citation to a file outside the repo. Inline `Color(red:...)`/hex only inside `DesignSystem/`. Tab bar is the native `TabView`; tab glyphs must be SF Symbols — arbitrary `Shape` views render blank in native tab items. `.glassEffect` on chrome only (bars, sheet headers, toasts), never cards or lists; adjacent glass needs a `GlassEffectContainer`. Motion goes through `AppMotion` only. No drop shadows on cards. The macro ring's centre label must fit inside the inner radius — fix overflow with a smaller font, never an abbreviation ("1.2k" is forbidden; the user reads the exact number).

## Already tried — reproduce the symptom before retrying

| Path | What happened |
|---|---|
| Generated 3D food renders replacing emoji | Shipped and rolled back the same day; owner device pass rejected render quality (`5e32932` → `c6f769e`, 385 URLs stripped) |
| Apple Sign In alongside Google | Abandoned 2026-07-12, branch deleted; Google is the only auth path |
| Standing XCUITests | Whole infra deleted 2026-07-12 (targets, seams, lanes). Throwaway probes are fine — deleted in the same run |
| Native `UICollectionView` diary rebuild, and the `delaysContentTouches` probe | Both fixed the swipe but lost prototype motion / didn't work on device; superseded by `RowSwipeRecognizer` (`1a48fde`) |
| Custom keypad + 7 fixes for keyboard-type-swap jitter | All rejected; owner accepted the ~1px jitter. Root cause is a SwiftUI re-round on keyboard TYPE change |
| `.fixedSize(vertical:)` for the CollapsingRow insert-snap | Looked fixed in the simulator, owner reverted after the device pass. Reproduce on device first |
| ScannerScreen component merge | Deliberately skipped during the minimalism audit — don't re-attempt blind |
| Editable kcal in the portion picker | Rolled back; nutrition stays read-only and recomputed |
| `inputAccessoryView` toolbars on Quick Add fields | Reverted (`CaloriestTextField`); dismissal is a global `resignFirstResponder` from a tap layer |
| Gemini section: header before launch, skeletons behind the idle CTA, full-section shimmer, slide-up result pop-in | Each removed after an owner device pass; the section fades in place, header appears only after launch |
| Swipe-to-delete on library/product rows | Deliberately rejected — the screen's loop is rapid tap-multi-select, and diary muscle memory would delete library products by accident. Long-press menu instead |
| `.id(step)` + custom transition onboarding router | Replaced by native `NavigationStack` push/pop — the custom one cached direction wrongly on back and showed a blank frame |
| `.ignoresSafeArea(.keyboard)` at the onboarding root | Broke the Continue button position and reversed the header jump; fix lives at the navigation trigger (pitfalls 13–14) |

## Food data proxy

All food data via `https://caloriest-api.comeodore.services` — never call retailers or food sites directly (ADR `food-data-source.md`; the Swift DTOs in `Networking/` are the payload contract of record, the proxy source lives in a separate repo).

- `/v1/search` — zakaz + Silpo in parallel, deduped proxy-side; persists nothing. `imageURL` here is a direct retailer CDN URL, display-only. Kcal-less items are filtered server-side; an omitted macro line is read as 0 via Atwater + EU tolerance, and the gate requires complete macros.
- `/v1/product` — routes by slug prefix; **persisting the pick is what makes `/v1/image/{slug}` resolvable**. No cache fallback on failure.
- `/v1/barcode/{ean}` — zakaz → Open Food Facts. Gemini is never in the barcode path. Echoes a zero-padded GTIN-14.
- `/v1/ai` — Gemini text search, ~15 s cold, 429 → `.rateLimited`. Positive lookups cached by lowercased query; no negative cache.
- `/v1/image/{slug}` — unauthenticated, immutable.
- Data endpoints require `Authorization: Bearer <Firebase ID token>` via the injected `tokenProvider`; a nil or failed token maps to `.offline` before any request fires. `404`/`found:false` is an honest miss returning `nil`, not an error.
- **No client-side retry or throttle** — the proxy and retailers tolerate the traffic (ADR). On 5xx show a toast and let the user re-tap. `CancellationError` propagates untouched and is swallowed at the call site.
- Firestore stays the system of record for all user data. The proxy also hosts recipe-share tokens and serves the AASA (`docs/infra/recipe-sharing-aasa/`). Nightly job 02–06 Kyiv: emoji + image backfill for docs lacking both.

App Check is deferred until launch (ADR `app-check-deferral.md`) — note that merely *linking* `FirebaseAppCheck` without a provider factory auto-installs DeviceCheck and 400-spams the log. Privacy: `PrivacyInfo.xcprivacy` committed, HTTPS only, no ATS exceptions, no analytics SDKs.

**Forbidden:** CloudKit, Cloud Functions, any custom backend except the proxy, SwiftData/CoreData (ADR `no-swiftdata.md`), AI-guessed cook-loss or photo→macros, any other auth provider, subscriptions/paywalls, ad/tracking SDKs. New libraries per ADR `library-policy.md`.

## Testing

- **XCTest only** (`CaloriestTests/`); Swift Testing not adopted. Run **only via fastlane**: `fastlane build_tests` / `fastlane unit_tests` — raw `xcodebuild test` is a BLOCKER. Background the run to a log; on abandon `pkill -9 xcodebuild; xcrun simctl shutdown all`.
- **`test-author` is the sole test-writing agent**, invoked in a separate run with fresh context. Per-feature coverage is mandatory: Domain math → worked example + boundary; Model → Codable round-trip; VM → state machine through a mock seam; Repository protocol → mock + VM test; Networking → shape tests. Escape hatch: the commit line "No tests added (justification)", only for changes untestable by construction.
- **Spec-first assertions** (skill: `caloriest-unit-tests`): expected values come from the spec, a skill, or a published formula, hand-computed BEFORE reading production code. A red spec-derived test means production is the bug → `XCTExpectFailure` + report. Mutating an expectation to match output is a BLOCKER.
- **No standing UI tests** — visual acceptance is the owner's device pass. An agent may write a throwaway XCUITest probe to drive the app into a state, then deletes it and its scaffolding in the same run.
- Firestore rules tests before any rules deploy: `cd firebase && firebase emulators:exec --only firestore "cd tests && npm test"`; every match block needs ≥1 allow and ≥1 deny.

## Workflow

One feature = one commit.

1. Read the relevant skill/ADR before editing its area. Verify unstable knowledge (framework/API currency) by research instead of guessing; surface uncertainty instead of burying it.
2. Local checks green: build, `fastlane unit_tests`, `swiftlint --strict`, `swiftformat --lint` (swiftformat strips redundant `Sendable` — don't write it).
3. `code-reviewer` reviews the diff; on APPROVE the implementing agent commits immediately; on NEEDS DISCUSSION stop and surface to the owner.
4. Conventional Commits: `<type>: <imperative summary ≤72 chars>` + a 1–2-line WHY + `Tests: N added` (or the justification line). Types `feat/fix/refactor/chore/test/docs/style`. Never `git push`, never open PRs, stage specific paths (never `-A`/`.`).

Shipping goes through `fastlane beta` / `fastlane archive` only (skill: `caloriest-release`) — never a hand-rolled `xcodebuild archive`, altool, or Organizer upload. Uploading is owner-triggered: never run `beta` unasked.

Don't commit when: checks failed, blockers remain, the change spans multiple features, this file changed (the main session owns spec commits), or the user said don't. Pre-approved without confirmation: `xcodebuild` build/archive, fastlane lanes, Firebase CLI, `npm test` in `firebase/tests/`, `xcrun simctl`, non-destructive git. `.claude/settings.local.json` is the deny/ask source of truth.

## Logging

`os.Logger`, subsystem `com.caloriest.app`, one logger per category (`"Auth"`, `"Repository.Profile"`, `"Networking.Food"`, …) via the `Logger.caloriest(_:)` factory. Every message opens with the `[Tag] ` prefix — the `category:` field is invisible in Xcode stdout. Mandatory: errors, warnings, and key transitions (auth state, Firestore commits, network lifecycle); routine happy-path logging is optional — prefer less. `privacy: .private` on user-derived values; never log tokens or emails. No `print`/`NSLog` outside `#if DEBUG`; never gate `os.Logger` behind `#if DEBUG` (`.debug` is stripped in release anyway).
