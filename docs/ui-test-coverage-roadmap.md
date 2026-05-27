# UI test coverage roadmap

Living doc for the XCUITest UI-coverage effort against `CaloriestUITests/`. **Each batch lands in its own session.** Mirror of the unit-test roadmap in shape; the testing goal is different — UI tests assert *"the user can complete this flow"*, not pure logic.

Open this doc at the start of any "cover X with UI tests" session. It states what's done, what's next, and the spec sources.

## The standing rules (re-read every session)

1. **The four CLAUDE.md §0 rules apply identically to `CaloriestUITests/`.** Rule #1 (design fidelity — no `Thread.sleep` patches around animation regressions, surface them instead). Rule #2 (logging — every page-object action wraps in `TestLogger.step(...)`). Rule #3 (no comments — zero `//` / `///` / `/* */` / `// MARK:`). Rule #4 (no previews — N/A for tests).
2. **Spec-derived flows, not implementation-replays.** A UI test asserts what the user must be able to do per CLAUDE.md prose (§5 onboarding, §7.1 Calories tab, §7.2 AddFoodSheet, §5.6 sign-out sequence, `caloriest-undo-delete` skill). NOT "navigate the same elements the code happens to render today". If a flow test exercises only the current view-tree shape, it's a characterization test — flag and rewrite against the spec.
3. **Framework — XCTest + XCUIApplication only.** CLAUDE.md §12.1. No Swift Testing.
4. **Every public page-object method that does something wraps in `TestLogger.step(...)` and returns either `Self` (in-screen) or the next page-object (navigation transition).** Skill §4.1. The test reads as a story; the xcresult activity tree renders failures hierarchically.
5. **Identifiers from `CaloriestShared.AccessibilityID` only.** No string literals in tests, no `"button.foo"` in Views. New identifier = single-file change in `AccessibilityID.swift` + an `id(for:)` helper in `AccessibilityID+Typed.swift` if it varies by enum case. Skill §2.
6. **Containers carry `.accessibilityElement(children: .contain)` BEFORE `.accessibilityIdentifier(...)`** when the container also has children with their own ids. Skill §2.3 — the SwiftUI cascade pitfall.
7. **Test-mode branches gated under `UITestEnvironment.isRunningUITests` master gate.** Skill §3. Never copy real production logic; the branch is short, deterministic, no network.
8. **Three test-kind labels** map from the unit-test playbook to UI:
   - `test_<screen>_<scenario>_<expectedFromSpec>` — spec-derived (default).
   - `test_<screen>_<scenario>_matchesDesignContract` — visual-shape characterization paired with a spec-derived test (rare; almost always prefer flow assertion).
   - `test_<screen>_<scenario>_smokeReachable` — smoke (one per screen minimum per skill §6).

## Session protocol — how to run a batch

1. **Open this roadmap** + `.claude/skills/caloriest-ui-tests/SKILL.md`. Mark the chosen batch's checkbox below as "in progress".
2. **Delegate to `ui-test-author`** with a prompt that names: scope page-objects, scope smoke/flow tests, spec sources to consult, expected test count, file layout, hard rule reminders.
3. `ui-test-author` writes page objects + tests, runs `xcodebuild test -only-testing:CaloriestUITests/<NewSuite>`, returns structured report including any production-side a11y / test-mode-branch additions needed (the §12.3 contract: page object + smoke + flow + AccessibilityID catalog + accessibilityIdentifier modifiers + launch-arg branch — all in one commit).
4. **Triage surfaced fidelity issues** with the user — e.g. animation timing flake, missing `.accessibilityElement(children: .contain)`, missing test-mode branch. UI tests surface different bugs than unit tests (cascade-overwrites, mock-state-vs-real-state divergence, sheet-detent issues on iOS 26).
5. **Hand off to `code-reviewer`** for spec-first compliance audit on the diff. Same `.claude/agents/code-reviewer.md` §8 anti-pattern checklist — adapted for UI tests (skill §8 / §8a).
6. **Commit on APPROVE** per CLAUDE.md §14. Conventional Commits subject: `test(ui): Batch N <surface> page objects + flows (M tests)`.
7. **Update this doc** — mark the batch DONE with commit SHA, append any lessons learned to "Cross-batch lessons".

## Progress

### Done

- [x] **Batch 0 — UI test framework + identifier catalog + 2 sample suites.**
  - Commit: `c519666 feat(testing): UI test framework + CaloriestShared package`.
  - `CaloriestUITests/` skeleton: `BaseUITest`, `BaseScreen`, `Wait`, `Predicate`, `TestLogger`, `XCUIElement+Extensions`, `XCUIApplication+Extensions`, `BaseUITest+Assertions`.
  - `CaloriestShared/Sources/CaloriestShared/AccessibilityID.swift` — full catalog for all in-scope surfaces (Welcome, 8 Onboarding screens, Calories, MealSection, AddFoodSheet with 4 sub-screens, Profile, TabBar).
  - `CaloriestShared/Sources/CaloriestShared/AccessibilityID+Typed.swift` — `mealSectionID(for:)`, `tabID(for:)`, `pillID(for:)`, `sexButtonID(for:)`, `rowID(for:)` (activity), `cardID(for:)` (goal).
  - Launch-arg + env-key contract: `UITestLaunchArgument` (`--ui-testing`, `--reset-state`, `--disable-animations`, `--skip-onboarding`, `--mock-signed-in`, `--mock-signed-out`, `--bypass-firebase`, `--seed-diary-fixture`), `UITestLaunchEnvironment` (`CALORIEST_MOCK_UID/USERNAME/DISPLAY_NAME/PROFILE_COMPLETE`, `CALORIEST_FIXED_NOW_ISO`).
  - Test-mode app-side branches: `CaloriestApp.init` skips GIDSignIn; `AuthCoordinator` 6-path branch (init/displayName/observe/signIn/signOut/deleteAccount); `SignedInGate.task(id:)` skips Firestore listener.
  - 2 sample page objects: `WelcomeScreen`, `CaloriesTabScreen`.
  - 2 sample smoke tests: `AppLaunchSmokeTests.test_welcome_isDisplayed_onCleanLaunch` (mock-signed-out cold launch), `CaloriesTabSmokeTests.test_caloriesTab_isDisplayed_whenMockSignedIn` (mock-signed-in + skip-onboarding lands on Calories).

- [x] **Batch 1 — Onboarding page objects + smokes (8 screens).** ~7 tests across 8 new page-object files + 1 shared helper.
  - Commit: `8ff35eb test(ui): Batch 1 onboarding page objects + smokes (7 tests)`.
  - 8 new page objects under `CaloriestUITests/Screens/Onboarding/` — `OnboardingHeader`, `UsernameScreen`, `AboutScreen`, `BodyScreen`, `ActivityScreen`, `GoalScreen`, `PaceScreen`, `RevealScreen`. `WelcomeScreen.tapContinue()` retyped from `-> Self` to `-> UsernameScreen` to match the page-object-returns-next-page-object navigation pattern.
  - 7 `_smokeReachable` smokes in `CaloriestUITests/Tests/Smoke/OnboardingSmokeTests.swift` covering Username → Reveal. Welcome smoke stays in the extant `AppLaunchSmokeTests` per Batch 0.
  - **Approach taken — (A) ride-forward smokes** from Username via `--mock-signed-in + CALORIEST_MOCK_PROFILE_COMPLETE=false`. `--seed-onboarding-step` deferred to the hardening track; revisit when Batch 2 flow tests land.
  - **Test-mode wiring added:** `--mock-username-available` (CaloriestShared + UITestEnvironment getter + branch inside `UsernameViewModel.scheduleAvailabilityCheck` placed AFTER `recompute()` so empty/invalid/short/reserved precursor gates still apply). Collapses the 380 ms debounce + Firestore roundtrip to a deterministic `.available` pill.
  - **Production-side a11y touched:** `AccessibilityID.Onboarding.About.yearWheelDoneButton` added to the catalog; matching `.accessibilityIdentifier(...)` modifier on `OnbYearWheel`'s Done button (leaf Button — no `.accessibilityElement(children: .contain)` needed).
  - **code-reviewer verdict:** APPROVE — no blockers, no majors. Two minors (rename `ActivityScreen.continueIsHittable` → `continueIsEnabled` for accuracy since predicate polls `isEnabled`; deterministic seed for `enterUsername(...)` instead of `Int.random`). Two nits (out-of-scope `OnbHeader` progress-strip cascade hardening; defensive `Wait.longTimeout` on `waitForPillAvailable` could drop to `Wait.defaultTimeout`).

- [x] **Batch 2 — Onboarding end-to-end flow tests.** 3 tests in 1 flow file.
  - Commit: `ee51595 test(ui): Batch 2 onboarding end-to-end flow tests (3 tests)`.
  - 3 flow tests in `CaloriestUITests/Tests/Flows/OnboardingFlowTests.swift`: `test_onboarding_loseFlow_endsOnCaloriesTab_perSchema5_3_5_4`, `test_onboarding_maintainSkipsPaceForwardAndBackward_perSchema5_3`, `test_onboarding_gainFlow_endsOnCaloriesTab_perSchema5_3`. Each ~3 min on erased iPhone 17 Pro / iOS 26.2; all green.
  - **Flow 4 deferred** (username-collision). Needs `--seed-usernames=<comma-list>` test-mode env that precedes `--mock-username-available` precedence; queued for a Hardening-track sub-batch or Batch 3.x.
  - **Production-side touched (test-mode bypass + a11y wiring):** New `onFinished: () -> Void = {}` parameter on [OnboardingFlowView.swift](Caloriest/Views/Onboarding/OnboardingFlowView.swift) propagated from [SignedInGate.swift](Caloriest/App/SignedInGate.swift) so the gate flips synchronously after `RevealStepView.onFinished` fires post-commit (production listener-driven path still runs, idempotently absorbed by the `if profileComplete != next` guard). New `UITestEnvironment.isRunningUITests` outermost branch in [RevealStepView.swift](Caloriest/Views/Onboarding/Steps/RevealStepView.swift) `handleStartTracking()` that skips `commitOnboarding` under UI tests, fires `onFinished()` directly. Undo-toast identifier moved from [CaloriesView.swift](Caloriest/Views/Calories/CaloriesView.swift)'s always-mounted `.overlay { UndoToastOverlay() }` to the conditional `toastSurface(pending:)` view inside [UndoToastOverlay.swift](Caloriest/Views/Calories/Components/UndoToastOverlay.swift), with `.accessibilityElement(children: .contain)` per §2.3 (the cascade fix that REQUEST-CHANGES caught — see lesson below). `undoButton` identifier added pre-emptively for Batch 3's undo-deletion flow.
  - **Page object extensions:** `CaloriesTabScreen.revealRootIsAbsent` (uses `kcalHero` as Reveal-presence proxy), `undoToastIsAbsent`, `assertReached()`. `PaceScreen.rootIsAbsent`. `RevealScreen.tapBackToGoal()` + `tapBackToPace()` (same back chevron tap, asymmetric return types — `tapBackToPace()` unused this batch, queued for Batch 3+).
  - **code-reviewer verdict:** REQUEST CHANGES → APPROVE after one MAJOR fix. The MAJOR was the canonical §2.3 cascade pitfall — `toastSurface(pending:)` is a structural HStack, so the new `undoToast` identifier on it overwrote the descendant `undoButton` identifier. Fixed by inserting `.accessibilityElement(children: .contain)` immediately above the `.accessibilityIdentifier(...)` modifier. Three minors (pre-emptive `undoButton` identifier scope, `assertReached()` defined but not yet called, swiftformat reformat of three pre-existing single-line getters bundled with functional change). Four nits (production timing characterization, default-closure backwards-compat, duplicated env bootstrap across three tests, unused `tapBackToPace()`).

### Up next

- [ ] **Batch 3 — Calories tab + Calendar + WeekNav + Meal sections + Undo flow.** ~6-8 tests across 1 extended page object + 1 new flow file.
  - **Page object extensions:** `CaloriestUITests/Screens/CaloriesTabScreen.swift` — extend with `tapCalendarToggle()`, `swipeRowToDelete(at:in:)`, `assertUndoToastVisible(for:)`, `tapUndo() -> Self`, `assertRowVisible(_:in:)`, `assertRowAbsent(_:in:)`. Plus a new `MealSectionPageObject` for per-row interactions.
  - **Files to create:**
    - `CaloriestUITests/Screens/MealSectionScreen.swift` — page object for a single meal section.
    - `CaloriestUITests/Tests/Smoke/CaloriesSmokeTests.swift` — extend `CaloriesTabSmokeTests` with the calendar disclosure + week-nav + 4-meal-section visibility (3-4 smokes).
    - `CaloriestUITests/Tests/Flows/UndoDeletionFlowTests.swift` — undo-delete user journey.
  - **What to assert (smokes):**
    - All 4 meal sections render (`mealBreakfast`, `mealLunch`, `mealDinner`, `mealOther`) — CLAUDE.md §7.1 "4 meal sections … in fixed order".
    - Tap title → calendar disclosure expands (some calendar element becomes hittable).
    - Week-nav row visible with the current date highlighted (need a `currentDayCell` identifier — flag as prereq if missing).
  - **What to assert (flows):**
    - `test_caloriesTab_swipeDeleteRow_showsUndoToastWithFoodName_perSkillContract` — seed one diary entry, swipe-delete, assert toast appears with the food name.
    - `test_caloriesTab_swipeDeleteThenUndo_restoresRow_perSkillContract` — undo path; row reappears, toast dismisses.
    - `test_caloriesTab_swipeDeleteWindowExpires_rowStaysGone_perSkillContract` — wait 4+ seconds (or use a `--undo-window=ms` test arg to shorten); row is gone permanently.
  - **Spec sources:** CLAUDE.md §7.1, `caloriest-undo-delete` skill.
  - **Prerequisite — diary fixture seeding.** `--seed-diary-fixture` is a parked launch arg. Need to wire it: under UI-test mode + `--seed-diary-fixture`, `SignedInGate` or `DiaryRepository` injects N predictable rows (e.g. 3 breakfast + 2 lunch entries with known food names). Tests then assert against the fixture. Without this prereq, swipe-delete tests need to drive Quick Add first — bigger flow than the test scope wants.

- [ ] **Batch 4 — AddFoodSheet root + Search sub-screen.** ~6-8 tests across 2 page objects + 1 flow file.
  - **Files to create:**
    - `CaloriestUITests/Screens/AddFoodSheet/AddFoodSheetScreen.swift` — sheet root with dismiss button + sub-screen segmented control.
    - `CaloriestUITests/Screens/AddFoodSheet/SearchScreen.swift` — search field, submit, clear, 3 tab buttons (Library/Recent/Favorites), results list, empty state.
    - `CaloriestUITests/Tests/Smoke/AddFoodSheetSmokeTests.swift` — sheet presents from a meal's "+", dismisses on swipe-down.
    - `CaloriestUITests/Tests/Flows/SearchFlowTests.swift` — search-only-on-tap journey.
  - **What to assert (smokes):**
    - `test_addFoodSheet_presentsFromMealAdd_perSchema7_2` — tap "+" on Breakfast → sheet visible; sheet's dismiss button hittable.
    - `test_addFoodSheet_dismissReturnsToCalories_perSchema7_2` — tap dismiss → back on Calories; ensure sheet is gone.
    - `test_searchSubScreen_threeTabsHittable_perSchema7_2_1` — Library/Recent/Favorites tabs all hittable.
  - **What to assert (flow tests):**
    - `test_search_typingDoesNotFireQuery_perSchema7_2_1_searchOnlyOnTap` — type into search field, wait 2 seconds, assert offResults list shows empty state. CLAUDE.md §7.2.1 "Search-only-on-tap is non-negotiable".
    - `test_search_submitTriggersQuery_perSchema7_2_1` — type + tap Search → results list populates (need a `--mock-off-search-result=<json>` test arg OR rely on a stub Library fixture). Flag as prereq.
    - `test_search_clearResetsTypedAndResults_perSchema7_2_1` — clear button resets typed + offResults. CLAUDE.md §7.2.1.
    - `test_search_tabSwitchToRecent_hidesOFFOverlay_perSchema7_2_1` — switch to Recent tab; OFF results no longer visible.
  - **Spec sources:** CLAUDE.md §7.2 (Add sheet), §7.2.1 (Search), `caloriest-add-food-sheet` skill.
  - **Prerequisite — mock OFF response injection.** Today's `OpenFoodFactsClient` hits the real network. UI tests should stub via a `--mock-off-response=<base64>` env or a built-in fixture map. Pattern: app-side `OpenFoodFactsClient` checks `UITestEnvironment.isRunningUITests` and returns canned `OFFSearchResponse` instead of firing. Surface as `ios-engineer` refactor.

- [ ] **Batch 5 — AddFoodSheet Scan + Quick Add + Portion picker.** ~6-8 tests across 3 page objects + 1 flow file.
  - **Files to create:**
    - `CaloriestUITests/Screens/AddFoodSheet/ScanScreen.swift` — viewfinder, torch toggle, permission-denied state, not-found state.
    - `CaloriestUITests/Screens/AddFoodSheet/QuickAddScreen.swift` — name + 4 numeric fields + Save button.
    - `CaloriestUITests/Screens/AddFoodSheet/PortionScreen.swift` — grams field, stepper +/−, live preview, Add button.
    - `CaloriestUITests/Tests/Smoke/AddFoodSheetExtrasSmokeTests.swift` — Scan unsupported branch (simulator), QuickAdd fields visible, Portion picker reachable.
    - `CaloriestUITests/Tests/Flows/QuickAddFlowTests.swift` — Quick Add commits to diary.
  - **What to assert (smokes):**
    - `test_scan_simulatorShowsUnsupportedState_perSchema7_2_2` — `DataScannerViewController.isSupported == false` on sim; assert the unsupported state is shown. CLAUDE.md §7.2.2: *"gate on `DataScannerViewController.isSupported` (returns false on Simulator)"*.
    - `test_quickAdd_allFieldsVisible_perSchema7_2_3` — name + kcal + protein + fat + carbs + Save button all visible.
    - `test_portion_visibleFromSearchTap_perSchema7_2_4` — tap a Library row → Portion picker appears with `grams` pre-filled.
  - **What to assert (flow tests):**
    - `test_quickAdd_commitAddsRowToBreakfast_perSchema7_2_3` — open AddFoodSheet on Breakfast → Quick Add → fill name + kcal=300 → Save → row appears in Breakfast section with name + kcal.
    - `test_quickAdd_canSaveGate_disabledUntilKcalAndName_perSchema7_2_3` — empty name → Save disabled. Add name only → still disabled (kcal=0). Add kcal → Save enabled. CLAUDE.md §7.2.3 `canSave: Bool { kcal > 0 && !name.trimmedNonEmpty.isEmpty }`.
    - `test_portion_gramsStepperAndLivePreviewUpdates_perSchema7_2_4` — open Portion picker → tap +5 times → grams field reads `(default + 5)` (or however the stepper increments); live preview macros scale proportionally. CLAUDE.md §7.2.4 live recompute formula.
  - **Spec sources:** CLAUDE.md §7.2.2 (Scan), §7.2.3 (Quick Add), §7.2.4 (Portion picker), `caloriest-add-food-sheet` skill.
  - **Watch for:** `DataScannerViewController` is unsupported on iPhone 17 Pro sim — every Scan happy-path test will only verify the unsupported branch. A future device-suite (real iPhone with camera permission) covers the scanning happy path. Document the gap.

- [ ] **Batch 6 — Profile + Sign-out + Tab switching.** ~4-5 tests across 1 page object + 1 flow file.
  - **Files to create:**
    - `CaloriestUITests/Screens/ProfileScreen.swift` — identity card, appearance segmented, sign-out button, confirm alert.
    - `CaloriestUITests/Tests/Smoke/ProfileSmokeTests.swift` — Profile reachable, identity card shows the mock display name.
    - `CaloriestUITests/Tests/Flows/SignOutFlowTests.swift` — sign-out journey.
    - `CaloriestUITests/Tests/Flows/TabSwitchFlowTests.swift` — tab switching does not lose state.
  - **What to assert (smokes):**
    - `test_profile_isDisplayed_whenMockSignedIn_perSchema7_3` — tap Profile tab → identity card visible with the mock display name.
    - `test_profile_appearanceSegmentedHittable` — both Light + Dark options hittable.
  - **What to assert (flow tests):**
    - `test_signOut_confirmTakesUserToWelcome_perSchema5_6` — Profile → Sign out → confirm alert → tap confirm → Welcome screen visible. CLAUDE.md §5.6 sequence.
    - `test_signOut_cancelKeepsUserOnProfile_perSchema5_6` — sign-out alert → cancel → still on Profile.
    - `test_tabSwitch_caloriesToProfileToCalories_preservesScrollPosition` (optional) — switch tabs back; scroll position preserved.
  - **Spec sources:** CLAUDE.md §5.6 (sign-out sequence), §7.3 (Profile tab).

### Hardening track (orthogonal to batches)

- [ ] **`--seed-diary-fixture` test-mode wiring.** Currently a parked launch arg (UITestLaunchArgument case exists but no app-side branch). Needed by Batch 3 (Calories swipe-delete tests). Wire under `UITestEnvironment.shouldSeedDiaryFixture` → `SignedInGate` or `DiaryRepository.entriesQuery(uid:day:)` returns a hardcoded fixture of 3 breakfast + 2 lunch + 1 dinner entries with predictable food names + kcal values.
- [ ] **`--seed-onboarding-step=<step>` test-mode arg.** Currently no way to land directly on a mid-onboarding screen. Needed by Batch 1 smoke tests if they're to be fast (otherwise each smoke rides through every preceding step). Add to `UITestLaunchArgument`, branch on `UITestEnvironment.seedOnboardingStep`, drive `OnboardingDraftViewModel` to the requested step with reasonable defaults (sex=.male, dob=1990-01-01, height=175, weight=80, activity=.moderate, goal=.lose). No Firestore writes per the deferred-commit pattern (§5.3).
- [ ] **`CALORIEST_FIXED_NOW_ISO` wire-up.** Already a parked env key. Needed by Batch 2 (Reveal kcal literal assertions) and Batch 3 (calendar / week-nav assertions against a known "today"). Wire through `UITestEnvironment.fixedNow: Date?` (extant getter) to `OnboardingDraftViewModel.ageYears` + `AppCalendar.today()` + `DiaryRepository.entriesQuery(day:)`. Production paths read `Date()`; UI-test mode reads the fixed value if set, otherwise falls through.
- [ ] **`--mock-off-response` test-mode wiring for OFF stubs.** Needed by Batch 4 (Search flow tests). Pattern: app-side `OpenFoodFactsClient.search(query:pageSize:)` checks `UITestEnvironment.isRunningUITests` first; if true, return a canned `OFFSearchResponse` (either hardcoded fixture map keyed by query string, or base64-encoded JSON via env). No real network hit in UI tests. Smaller alternative: add a `MockOpenFoodFactsClient` to the app target's test-mode init path (riskier — app target shouldn't depend on test fixtures).
- [ ] **Device-only Scan test suite.** `DataScannerViewController.isSupported == false` on every Xcode simulator. Batch 5 covers only the unsupported state. A future device-suite would cover the happy path (scan a printed EAN-13 → OFF response → portion picker). Out of scope for now; document.
- [ ] **A11y cascade audit across remaining screens.** Skill §2.3 + the May-2026 build lesson. Every container in `Caloriest/Views/` that carries `.accessibilityIdentifier(...)` AND has children with their own identifiers MUST precede it with `.accessibilityElement(children: .contain)`. Audit: grep for `.accessibilityIdentifier(` in `Caloriest/Views/` and verify each callsite either has `.contain` above it or is on a leaf view (Button/TextField/Text). A future batch may surface missing modifiers and ship a `chore(views): a11y cascade modifiers` commit.
- [ ] **Dual-appearance UI test runs.** Currently every test runs in the simulator's default appearance (system). Per CLAUDE.md §13.3 step 6 (Rule #1's "4-PNG static matrix") fidelity is checked via the dev loop, not the test suite — but a `XCUIDevice.shared.appearance = .dark` toggle in `BaseUITest` (or a dedicated `DarkModeSmokeTests`) would cheaply double the coverage. Park until needed.
- [ ] **Reduce Motion test pass.** `--disable-animations` is currently a cosmetic launch hint; no app-side branch consumes it. A future Reduce Motion accessibility-driven path (§11.3 "Map all three curves to a single `AppMotion` namespace … so a future Reduce Motion fallback flips them in one place") would justify wiring + a smoke that asserts no `transition.move(...)` plays when reduce motion is on.

## Cross-batch lessons (append after each batch)

**Batch 1 — Onboarding page objects + smokes (`8ff35eb`).**

- **Ride-forward smokes are tractable for an 8-screen flow.** 8 page objects + 7 smokes landed in one commit at +536 LOC with no `--seed-onboarding-step` plumbing. The escape-hatch path in the Batch 1 prereq held up — `--seed-onboarding-step` stays parked. Re-evaluate when Batch 2 flow tests land or when a smoke crosses ~30s individual runtime.
- **Pattern for "external dependency gates a smoke" — collapse the dependency in-place, gated under `UITestEnvironment.isRunningUITests`, placed AFTER the existing validation precursor gates.** `--mock-username-available` short-circuits the 380 ms debounce + Firestore roundtrip inside `UsernameViewModel.scheduleAvailabilityCheck` so the `recompute()` empty/invalid/short/reserved gates still fire correctly. The branch is short, deterministic, and doesn't duplicate production logic. Use this shape for `--mock-off-response` (Batch 4) and `--seed-diary-fixture` (Batch 3).
- **Naming hygiene for `Wait`-predicate-driven getters:** when a getter polls `isEnabled` (because a custom `ButtonStyle` like `OnbCtaButtonStyle` masks `isHittable` under `.disabled(true)`), name it `…IsEnabled`, not `…IsHittable`. Surfaced as MINOR #1 on `ActivityScreen.continueIsHittable` — left as-is in Batch 1 for symmetry with sibling screens; if the pattern repeats in Batch 4/5, do a single rename pass across the catalog.
- **`OnbHeader` progress-strip cascade hardening pending.** The pre-existing `HStack` on [OnbHeader.swift](Caloriest/Views/Onboarding/Atoms/OnbHeader.swift) carrying `AccessibilityID.Onboarding.Header.progressStrip` lacks `.accessibilityElement(children: .contain)`. Not biting today (no descendant has an id), but exactly the shape §2.3 warns against. Pick up in a future hardening commit or whenever a per-dot identifier is added.
- **Catalog gaps surface as you go.** Only one new identifier (`yearWheelDoneButton`) was needed for Batch 1 despite touching 8 screens — Batch 0's pre-seeded catalog covered the rest. Future batches: still grep `AccessibilityID.<TargetScreen>` before writing each page object to catch the gap early; an inline ZStack-modal sub-element is the most common miss.

**Batch 2 — Onboarding end-to-end flow tests (`ee51595`).**

- **The §2.3 cascade pitfall is the dominant Batch-2+ blocker class.** REQUEST-CHANGES round 1 caught a missing `.accessibilityElement(children: .contain)` on `UndoToastOverlay.toastSurface(pending:)` — the conditional surface was an HStack with both an `undoToast` identifier on the wrapper AND an `undoButton` identifier on a descendant Button. Cascade propagation would have silently broken Batch 3's undo-tap flow. Standing rule for any production-side a11y change: when moving or adding an identifier onto a non-leaf SwiftUI container that has descendants carrying their own identifiers, the `.contain` modifier is mandatory in the SAME commit, not the next one. Grep `Caloriest/Views/` for `.accessibilityIdentifier(` and audit every callsite for the modifier's presence as a Batch-end self-check.
- **Always-mounted overlay wrappers fail "is hidden" assertions silently.** Pre-batch `CaloriesView.swift` put `accessibilityIdentifier(undoToast)` on the `.overlay { UndoToastOverlay() }` wrapper — the overlay container always mounts (only its content is conditional via `if let pending = coordinator.visibleToast`), so `wait.forHidden(undoToast)` always returned `false` and "toast is hidden" assertions were impossible. Always anchor a conditional-content identifier to the conditional view itself, not its wrapping `.overlay { }` / `.background { }` / `.sheet { }` host. Audit any other identifier living on a `.overlay { ... }` modifier as a follow-up.
- **`onFinished` callback chains in production are an acceptable bypass for "test-mode breaks the Firestore listener path".** The §5.4 atomic Reveal commit normally drives the gate flip via `users/{uid}.profileComplete = true → ProfileRepository.observeUser → SignedInGate.profileComplete`. Test mode skips the Firestore write, so the listener path is broken under UI tests. Adding a `var onFinished: () -> Void = {}` with a default no-op on the onboarding root view + propagating it from the gate is the cleanest fix: production gains a synchronous post-commit gate flip (faster, idempotently absorbed by the existing `!=` guard against the now-redundant listener event), test mode gains the only working signal path. Pattern transfers to any test-mode shortcut where the production signal is async-listener-driven.
- **Batch-2 page-object lifespan is two commits, not one.** Several Batch 2 additions (`undoButton` identifier, `assertReached()`, `tapBackToPace()`) are wired pre-emptively for Batch 3+ rather than used by the three Batch 2 flow tests. code-reviewer flagged this as MINOR — the cleaner convention is "identifier + helper lands in the commit that uses it". For Batch 3+, ship a11y wiring exactly when the test that asserts against it lands; resist the urge to pre-emptively wire "we'll need this next batch" — leaves dead identifiers in the catalog if the next batch slips.
- **Flow tests stay range-asserting, not literal-asserting.** Reveal's BMR math depends on `Date()` via `OnboardingDraftViewModel.ageYears`. Flow tests verified presence (kcal hero mounts + formula chip + macro row + Start button hittable), not literal kcal values — that's unit-test territory per the roadmap. `CALORIEST_FIXED_NOW_ISO` parked env stays parked. Re-evaluate only if a flow test needs deterministic time for a non-math reason (e.g., week-nav rendering against "today").

## Cross-references

- `.claude/skills/caloriest-ui-tests` — the playbook (read §0–§3 every session).
- `.claude/agents/ui-test-author.md` — agent prompt template.
- `.claude/agents/code-reviewer.md` §8 + §8a — UI-test review checklist.
- `CaloriestShared/Sources/CaloriestShared/AccessibilityID.swift` — identifier catalog.
- `CaloriestShared/Sources/CaloriestShared/UITestLaunchArgument.swift` — launch-arg + env-key catalog.
- `Caloriest/Support/UITestEnvironment.swift` — app-side ProcessInfo reader.
- `CaloriestUITests/Helpers/` — framework primitives.
- CLAUDE.md §0 (four standing rules), §5 (auth + onboarding), §7 (Calories tab + AddFoodSheet + Profile), §12 (testing mandate), §13.1 (ui-test-author scope), §13.3 (pre-action verification).
- `docs/test-coverage-roadmap.md` — sibling unit-test roadmap. Both roadmaps share batch protocol, hardening-track shape, and cross-batch-lessons template.
