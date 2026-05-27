# Unit test coverage roadmap

Living doc for the spec-first XCTest coverage effort. **Each batch lands in its own session.** Open this doc at the start of any "cover X with tests" session — it states what's done, what's next, and the spec sources.

## The standing rules (DO NOT skip — re-read every session)

1. **TEST RULE #1 — assert the SPEC, not the IMPLEMENTATION.** Every expected literal is derived from an independent source (CLAUDE.md section, `.claude/skills/caloriest-*`, published formula, RFC, external API doc). Compute by hand BEFORE writing the assertion. The full authoring loop lives in `.claude/skills/caloriest-unit-tests` §0.1.
2. **Bug-surfacing protocol** (`.claude/skills/caloriest-unit-tests` §0.4): when a spec-derived test goes RED and the spec computation checks out, the **production code is the bug**. Wrap the assertion in `XCTExpectFailure` with the structured message (file:line, spec source, recommended fix), list it in the agent report's "Bugs surfaced" section. `ios-engineer` picks up the fix in a separate `fix:` commit. **Never** mutate the expected value to match current output.
3. **Framework:** XCTest only. No Swift Testing. No snapshot tests. CLAUDE.md §12.1.
4. **No comments in test code** (Rule #3), no `print` / `NSLog` (Rule #2), `@MainActor final class FooTests: BaseTestCase` per skill §3 (workaround for `swiftlang/swift#87316`).
5. **Three test-kind labels** per skill §0.3:
   - `test_<unit>_<scenario>_<expectedFromSpec>` (default — bug-finding)
   - `test_<unit>_<scenario>_matchesPublishedTable_<source>` (table verification)
   - `test_<unit>_<scenario>_characterizesCurrentBehaviour` (snapshot — sparingly, paired with spec-derived test)

## Session protocol — how to run a batch

1. **Open this roadmap** + `.claude/skills/caloriest-unit-tests/SKILL.md`. Mark the chosen batch's checkbox below as "in progress".
2. **Delegate to `test-author`** with a prompt that names: scope files, spec sources to consult, expected test count, file layout, hard rule reminders. The Batch 1 prompt in commit `372ca43`'s history is the template.
3. `test-author` writes tests, runs `xcodebuild test -only-testing:CaloriestTests/<NewSuite>`, returns structured report with "Bugs surfaced" section (may be empty).
4. **Triage surfaced bugs** with the user:
   - For each bug: decide whether to fix immediately (`fix:` commit follows the `test:` commit) OR defer (test stays wrapped in `XCTExpectFailure`).
   - If fixing now: delegate to `ios-engineer` for the fix; have `test-author` remove the `XCTExpectFailure` wrapper afterward (or land both in one `fix:` commit per the CalendarDay precedent).
5. **Hand off to `code-reviewer`** for spec-first compliance audit (`.claude/agents/code-reviewer.md` §8a). Pay attention to: "run-and-paste", "expected ≡ actual", "characterization-only", "spec-less mock seeding".
6. **Commit on APPROVE** per CLAUDE.md §14. Conventional Commits subject: `test: Batch N <layer> spec-first coverage (M tests)`.
7. **Update this doc** — mark the batch DONE with commit SHA, append any lessons learned to "Cross-batch lessons".

## Progress

### Done

- [x] **Batch 0 — UI test framework scaffold + spec-first principle baked into docs.**
  - Commits: `c519666 feat(testing): UI test framework + CaloriestShared package`.
  - CLAUDE.md §12.3.1, `.claude/skills/caloriest-unit-tests` §0 (five standing rules), `.claude/agents/test-author.md`, `.claude/agents/code-reviewer.md` §8a updated with spec-first protocol.

- [x] **Batch 1 — Domain layer.** 12 files, 165 tests + 7 follow-up (172 total). 1 bug surfaced and fixed.
  - Commits: `372ca43 test: Batch 1 Domain spec-first coverage (165 tests)`, `0170437 fix(domain): CalendarDay.init?(iso:) rejects calendar-invalid dates`.
  - Files covered: `AppCalendar`, `BMR`, `CalendarDay`, `DailyTotals`, `KcalFloor`, `MacroGrams`, `MacroSplit`, `PaceKcal`, `PaceOption`, `ReservedUsernames`, `TDEE`, `UsernameValidator`.

### Up next

- [ ] **Batch 2 — Models layer (Codable round-trip).** ~24-36 tests across 6 files.
  - **Files:** `Caloriest/Models/AppUser.swift`, `PrivateProfile.swift`, `DiaryEntry.swift`, `Food.swift`, `OFFProduct.swift`, `SelectedFood.swift`.
  - **Test files to create:** `CaloriestTests/Tests/Models/<Model>CodableTests.swift` (one per Codable type).
  - **Spec sources:**
    - CLAUDE.md §6 (Firestore document layout — every field, every type, every defensive shim).
    - CLAUDE.md §7.2 (AddFoodSheet — `SelectedFood`, OFFProduct fields, Quick Add per-100g semantics).
    - CLAUDE.md §7.2.5 (`OpenFoodFactsClient` — OFF nutriment hyphenated keys, product-name fallback ladder, `status: 0` not-found).
    - Open Food Facts API docs (`world.openfoodfacts.org/api/v2/product/{barcode}.json` and `/cgi/search.pl` field schema) — WebSearch and cite.
  - **Encoder/Decoder:** `Firestore.Encoder()` / `Firestore.Decoder()` from `FirebaseFirestore`. Pure offline, no emulator. Add `@preconcurrency import FirebaseFirestore` at top of test files (mirrors production Models pattern per CLAUDE.md §3).
  - **What to assert per file:**
    - **AppUser**: `username` / `displayName` / `profileComplete` / `shareLibrary` / `createdAt` / `updatedAt` round-trip. `shareLibrary` defaults to `false` per §6.
    - **PrivateProfile**: `sex` / `dateOfBirth` / `heightCm` / `activity` / `goal` / `pacePerWeekKg` / `targetKg` / `deficitPct` / `macroSplit` round-trip. `pacePerWeekKg` and `targetKg` are nil for `maintain` per §5.3. `deficitPct` is derived from `paceFraction` at commit time per §6 — assert the formula `deficitPct == ±paceFraction`.
    - **DiaryEntry**: `day` / `meal` / `foodId` / `grams` / `cachedMacros` round-trip. **Critical:** the legacy `"snack" → .other` decode shim lives on `Meal` in `CaloriestShared`; assert that a Firestore doc with `meal: "snack"` decodes correctly via the Models layer too (defensive end-to-end test).
    - **Food**: `name` / `brand` / `barcode` / `per100g` / `defaultServingG` / `source` / `isFavorite` round-trip. `isFavorite` is lazily added: absent ≡ false per §6.
    - **OFFProduct**: hyphenated nutriment keys (`energy-kcal_100g`, `proteins_100g`, `fat_100g`, `carbohydrates_100g`) → camelCase Swift via `CodingKeys`. Every field is `Double?` per §7.2.5. Product-name fallback ladder.
    - **SelectedFood**: `Provenance` enum (`ownLibrary(foodId:)` vs `openFoodFacts(barcode:payload:)`) round-trip; `per100g` and `defaultServingG` propagation. Hashable conformance for `NavigationStack` path.
  - **Test factories:** create `CaloriestTests/Helpers/TestFactories.swift` with `makeMock(...)` on each Codable type. Pattern from `.claude/skills/caloriest-unit-tests` §5.1.
  - **Boundary cases:** nil `@DocumentID` / `@ServerTimestamp` round-trip behaviour (sentinel `Timestamp(seconds: 0)` per §7.2.6 offline note). OFF product with missing kcal → reject (per §7.2.5 "reject any hit that lacks `energy-kcal_100g`").
  - **Watch for:** SwiftLint custom rules, the `@preconcurrency import` requirement, `@DocumentID` not round-tripping cleanly outside the real SDK.

- [ ] **Batch 3 — ViewModels.** ~30-45 tests across 3 files.
  - **Files:** `Caloriest/ViewModels/OnboardingDraftViewModel.swift`, `SearchViewModel.swift`, `UsernameViewModel.swift`.
  - **Test files to create:** `CaloriestTests/Tests/ViewModels/<VM>Tests.swift`.
  - **Spec sources:**
    - CLAUDE.md §5 (Onboarding flow + draft VM + Reveal commit derivation).
    - CLAUDE.md §7.2.1 (Search — "search-only-on-tap" semantics, tab switching, debounce).
    - CLAUDE.md §5.3 (Username — regex, 4 pill states `available / taken / short / invalid` + `empty` resting, 380 ms debounce).
  - **Prerequisite — mock seam refactor.** Each VM under test must accept a protocol-typed repository at init. If the production VM constructs a concrete repo internally (e.g. `init() { self.repo = DiaryRepository() }`), surface as an `ios-engineer` refactor request BEFORE writing tests — add a designated `init(repo:)`. Pattern in `.claude/skills/caloriest-unit-tests` §2.3 + §5.2.
  - **Mocks to create:** `CaloriestTests/Helpers/Mocks/MockProfileRepository.swift`, `MockFoodRepository.swift`, `MockDiaryRepository.swift`. Each mock conforms to a protocol declared on the production side (test-author surfaces if missing); each method has a `handler` closure + `callCount` + `lastArgs` per skill §5.2.
  - **`@MainActor` on every VM test class.** Skill §3 + CLAUDE.md §4. VMs are `@Observable nonisolated final class` per CLAUDE.md §4 (workaround for `swiftlang/swift#87316`).
  - **Async testing:** `func test_<…>() async throws` directly. Use `await Task.yield()` once for child-task settle; use a `pollUntil(...)` helper (add to `CaloriestTests/Helpers/BaseTestCase+Assertions.swift`) for state-change waits.
  - **What to assert per VM:**
    - **OnboardingDraftViewModel**: derive `pacePerWeekKg + deficitPct` from `paceFraction × TDEE` at commit time per §5.3 + §6. `maintain` leaves both nil. Username lowercase + strip + cap-at-20 per §5.3. Continue gating per step. `goNext()` direction = 1, `goBack()` direction = −1. `maintain` skips Pace both forward AND backward.
    - **UsernameViewModel**: 4 pill states + `empty` resting (the prototype's 5th state `checking` is deliberately omitted per §5.3 — assert that the pill keeps prior state during debounce, not "Checking…"). 380 ms debounce. Continue disabled until `available`.
    - **SearchViewModel**: search-only-on-tap (`.onSubmit`, not `.onChange(of: typed)`). Clear button resets `typed = ""`, `searched = false`, `offResults = []`; keeps `committedQuery`. Tab switch hides OFF overlay when not `.library`. In-flight `searchTask` cancellation on re-submit.
  - **Watch for:** `Task` lifetime under XCTest, mock seed values that don't trace to a spec scenario (the "spec-less mock seeding" antipattern from skill §0.2).

- [ ] **Batch 4 — Networking layer.** ~12-16 tests across 2 files.
  - **Files:** `Caloriest/Networking/OpenFoodFactsClient.swift`, `SearchThrottle.swift`.
  - **Spec sources:** CLAUDE.md §7.2.5 + §7.6, `.claude/skills/caloriest-alamofire`, OFF API docs.
  - **What to assert:**
    - URL building: `world.openfoodfacts.org/api/v2/product/{barcode}.json?fields=...`. The `fields=` param is mandatory (without it response is ~30 KB per §7.2.5). Search endpoint `cgi/search.pl?...` shape.
    - Codable parsing: OFF nutriment hyphenated keys map to camelCase. `status: 0` returns nil product. Missing `energy-kcal_100g` rejects the hit.
    - Product-name fallback ladder: `product_name_{deviceLocale}` → `product_name_en` → `product_name` → `brands` → `"Untitled product"`.
    - User-Agent header set to `Caloriest/1.0 (hello@caloriest.app)` via `Alamofire.Session` adapter (per §3 invariant).
    - **`SearchThrottle` actor:** 10-search/min sliding window. Spec source: §7.6 OFF per-IP rate limit.
  - **Mock strategy:** `URLProtocol` subclass to stub `URLResponse` + body. Skill §2.5 + §5.4. Do NOT hit the real OFF endpoint from tests.

- [ ] **Batch 5 — Auth + Coordinators.** ~10-14 tests across 2 files.
  - **Files:** `Caloriest/Auth/AuthCoordinator.swift`, `Caloriest/Coordinators/DiaryDeletionCoordinator.swift`.
  - **Spec sources:** CLAUDE.md §5 (auth state machine), §5.6 (sign-out sequence), `.claude/skills/caloriest-undo-delete`.
  - **What to assert:**
    - **AuthCoordinator**: test-mode init branches (UI-tests path returns `.signedIn(uid:)` or `.signedOut` based on launch args). State-transition ordering: detach listeners → `Auth.signOut` → flip state → `Firestore.terminate` → `clearPersistence`. Per §5.6: failures in steps 4-5 are non-fatal; step 2 failure aborts.
    - **DiaryDeletionCoordinator**: 4-second undo window state machine. Per skill: optimistic UI shows item gone immediately, Firestore delete happens after window expires unless `undo()` called.
  - **Prereq:** AuthCoordinator's test-mode branches are heavily ProcessInfo-dependent. Inject the environment-source as a seam (add `init(environmentSource: () -> [String: String] = { ProcessInfo.processInfo.environment })`) before writing tests — surface as `ios-engineer` refactor.

- [ ] **Batch 6 — Repository (light, protocol-seam only).** ~10 tests across 4 files.
  - **Files:** `Caloriest/Repository/DiaryRepository.swift`, `FoodRepository.swift`, `ProfileRepository.swift`, `UsernameRepository.swift`.
  - **Spec sources:** CLAUDE.md §6 (data model), §7.2.6 (FoodRepository surface, `materializeAndLog` WriteBatch primitive), §5.4 (Reveal atomic commit).
  - **Scope:** Repositories are thin Firestore wrappers per CLAUDE.md §4. Most of the logic is the Firestore call itself, which we DON'T unit-test (no emulator at this tier). Test only the pure logic:
    - Query builders (`ownLibraryQuery`, `recentsQuery`, `favoritesQuery`) — assert the returned `Query` has the correct path / order / where clauses by inspecting `Query.description` or equivalent.
    - Argument shaping pre-WriteBatch in `materializeAndLog` — extract the pure assembly logic into a `static func` that returns `(Food, DiaryEntry)` from `(SelectedFood, grams, meal, uid)` and test that.
    - Username transaction commit ordering per §5.4.
  - **Watch for:** any repository method that needs a live `Firestore` instance — defer to a future `CaloriestIntegrationTests/` target (currently out of scope per §12.4).

### Hardening track (orthogonal to batches)

- [ ] **ReservedUsernames mirror parses firestore.rules at test time.** Current state (Batch 1): `CaloriestTests/Tests/Domain/ReservedUsernamesTests.swift:7-15` hand-mirrors the 32-entry set; catches Swift drift, not rules-file drift. Fix: read `firebase/firestore.rules`, extract the literal list inside `!(username in [ ... ])`, compare to `ReservedUsernames.set`.
- [ ] **`UITestEnvironment.fixedNow` allocates `ISO8601DateFormatter` per call** (Batch 0 NIT). Change to `static let isoFormatter = ISO8601DateFormatter()`.

## Cross-batch lessons (append after each batch)

### From Batch 1

- **The spec-first authoring loop works.** Test-author hand-derived 165 expected literals from Mifflin / NHLBI / Wishnofsky / ISO / Atwater / Helms / Iraki; not one was a run-and-paste. 0 bugs surfaced in Domain math (the production code matched the spec everywhere). The single bug (`CalendarDay.init?(iso:)` accepting overflow) was surfaced through systematic boundary thinking — exactly what spec-first thinking is supposed to catch.
- **The `caloriest-bmr-math` skill had a stale fixture** that test-author caught. Skill docs are spec-quality artifacts and need similar audit discipline — when a worked example in a skill says "female 60 kg 165 cm age 40 → 1318", and the spec computation says 1270.25, the skill is the bug. Fixed in the same session.
- **Banker's rounding via Swift `Double.rounded()` is the spec contract for `PaceKcal`.** Test that asserted `tdee 1750 × (1 − 0.10) / 10 = 157.5 → 158 → 1580` codified this; a future implementation that uses `.rounded(.up)` or `.rounded(.down)` will now fail loudly.
- **`Calendar.date(from:)` silently overflows invalid dates.** Round-trip identity check is the canonical fix. The pattern: after `date = cal.date(from: DateComponents(...))`, re-extract components and assert they equal the input. Codified in `CalendarDay.init?(iso:)` (commit `0170437`); reusable wherever the codebase parses a calendar-ish string.

## Cross-references

- `.claude/skills/caloriest-unit-tests` — full playbook (read §0 every session)
- `.claude/agents/test-author.md` — agent prompt template (Workflow per task)
- `.claude/agents/code-reviewer.md` §8 + §8a — what gets rejected and why
- CLAUDE.md §12 — testing mandate, framework choice, escape hatch
- CLAUDE.md §13.3 — pre-action verification (WebSearch, plan-before-edit, local verification)
- CLAUDE.md §14 — commit workflow (`code-reviewer` is the gate; APPROVE → commit)
