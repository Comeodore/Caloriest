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

- [x] **Batch 2 — Models layer (Codable round-trip).** 6 files, 47 tests. 3 bugs surfaced, 1 fixed, 2 deferred.
  - Commits: `6b80f29 test: Batch 2 Models Codable round-trip coverage (47 tests, 3 bugs surfaced)`, `74a83a5 fix(models): AppUser.init(from:) honors shareLibrary default (#AppUser-2)`.
  - Files covered: `AppUser`, `PrivateProfile`, `DiaryEntry`, `Food`, `OFFProduct` (+ `OFFProductResponse` + `OFFNutriments`), `SelectedFood`.
  - Infrastructure: `CaloriestTests/Helpers/TestFactories.swift` (7 makeMock factories), `BaseTestCase.swift` extended with a test-only named `FirebaseApp("CaloriestTestsApp")` + `MemoryCacheSettings` + `firestoreRoundTrip(_:)` / `firestoreDecodeDict(_:as:)` helpers (so `@DocumentID` / `@ServerTimestamp` round-trip through a real `DocumentReference` without network).
  - **Deferred bugs (stay XCTExpectFailure-wrapped):**
    - **#AppUser-1** — `AppUser.username: String?` → `String` per §6 (immutable once set, non-optional). Deferred by user May 2026 — fix needs legacy-doc decode strategy (`decodeIfPresent ?? ""` or strict-non-nullable). Test: `AppUserCodableTests.test_appUser_username_isNonOptional_perSchema6`.
    - **#OFFProduct-1** — `OFFProduct.resolvedDisplayName()` ladder inverted (`productName` checked before `productNameEn`); locale-prefixed `product_name_{deviceLocale}` lookup missing entirely. Per CLAUDE.md §7.2.5 ladder: `product_name_{locale}` → `product_name_en` → `product_name` → `brands` → `"Untitled product"`. Test: `OFFProductCodableTests.test_offProduct_resolvedDisplayName_prefersProductNameEnOverProductName_perSchema7_2_5`.

- [x] **Batch 3 — ViewModels.** 3 VM files + 1 router file (extracted), 54 tests + 2 PaceOption Domain-tier additions. 1 bug surfaced and fixed (`#VM-1`).
  - Commits: `d3f41e5 test: Batch 3 ViewModels spec-first coverage (54 tests, 1 bug surfaced)`, `8dd2738 fix(viewmodels): deficitPct returns nil for maintain (#VM-1)`. Prerequisite refactor: `335db82 refactor(viewmodels): protocol seams for VM testability`.
  - **Prerequisite refactor (separate commit):** `335db82 refactor(viewmodels): protocol seams for VM testability` — added `UsernameRepositoryProtocol` + `OpenFoodFactsClientProtocol` so VMs accept injectable mocks. Pattern from `.claude/skills/caloriest-unit-tests` §2.3 + §5.2.
  - Files covered: `OnboardingDraftViewModel`, `OnboardingRouter` (extracted to own suite), `SearchViewModel`, `UsernameViewModel`. PaceOption Domain-tier worked example for the lose-floor-filter clamp behavior backfilled in `PaceOptionTests.swift` (un-cited Batch-1 duplicates retired in the same commit).
  - Infrastructure: `MockUsernameRepository`, `MockOpenFoodFactsClient`, `BaseTestCase+Async.swift` (the `pollUntil(timeout:pollInterval:condition:)` MainActor helper for state-change waits).
  - **Bug #VM-1 — fixed in follow-up commit.** `OnboardingDraftViewModel.deficitPct: Double` returned `0.0` for `goal == .maintain` instead of `nil` per CLAUDE.md §6 schema `deficitPct: number?`. Risk: a maintain user could write `deficitPct: 0` to Firestore, contradicting the nullable schema. Fix: `var deficitPct: Double?` returning `nil` for `.maintain`. Test `OnboardingDraftViewModelTests.test_deficitPct_maintainGoal_isNil_perSchema6` flips green after the fix; the `XCTExpectFailure` wrapper drops.

- [x] **Batch 4 — Networking layer.** 16 tests across 2 files. 0 bugs surfaced (production OFF client + throttle match spec).
  - Commits: `358a53c refactor(networking): Session+Throttle init seam for OFF client tests` (prerequisite), `ed34c0f test: Batch 4 Networking spec-first coverage (16 tests, 0 bugs surfaced)`.
  - Files covered: `OpenFoodFactsClient` (URL building, User-Agent header, status:0 not-found, 429/503→rateLimited, 500→transport, URLError offline mapping, throttle pre-flight gate); `SearchThrottle` (reserve grant/deny, remaining math, zero-limit edge case, sliding-window stamp expiry).
  - Infrastructure: `CaloriestTests/Helpers/URLProtocolStub.swift` — Apple's URLProtocol-subclass pattern with `nonisolated(unsafe)` static handler + NSLock, plus a `makeStubbedSession()` factory wiring the production `OFFInterceptor` into a stubbed `Alamofire.Session`. Permitted test-only escape per skill §2.5.
  - Note: OFF Codable parsing (hyphenated keys, fallback ladder, status:0 JSON) was already covered at Models tier in Batch 2 — explicitly not duplicated. The deferred `#OFFProduct-1` bug (locale-prefixed `product_name_{deviceLocale}` lookup missing in `resolvedDisplayName()`) remains XCTExpectFailure-wrapped at Models tier per the original deferred-bug entry.

### Up next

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
- [ ] **`SearchThrottle` clock-seam injection.** Current state (Batch 4): `SearchThrottle.swift:18,33` reads `Date()` directly; `test_reserve_slidingWindow_stampsExpire_perSchema7_6` is the only time-dependent test in the batch (window=0.2s + sleep=0.3s for CI tolerance). Same calendar-drift category as Batch 3's `OnboardingDraftViewModel.ageYears`. Fix: add `clock: any Clock<Duration> = ContinuousClock()` to `SearchThrottle.init`, replace `Date()` calls with `clock.now`-derived values. Tests inject a mock clock and step it explicitly. Refactor — surface to `ios-engineer` when capacity allows.

## Cross-batch lessons (append after each batch)

### From Batch 1

- **The spec-first authoring loop works.** Test-author hand-derived 165 expected literals from Mifflin / NHLBI / Wishnofsky / ISO / Atwater / Helms / Iraki; not one was a run-and-paste. 0 bugs surfaced in Domain math (the production code matched the spec everywhere). The single bug (`CalendarDay.init?(iso:)` accepting overflow) was surfaced through systematic boundary thinking — exactly what spec-first thinking is supposed to catch.
- **The `caloriest-bmr-math` skill had a stale fixture** that test-author caught. Skill docs are spec-quality artifacts and need similar audit discipline — when a worked example in a skill says "female 60 kg 165 cm age 40 → 1318", and the spec computation says 1270.25, the skill is the bug. Fixed in the same session.
- **Banker's rounding via Swift `Double.rounded()` is the spec contract for `PaceKcal`.** Test that asserted `tdee 1750 × (1 − 0.10) / 10 = 157.5 → 158 → 1580` codified this; a future implementation that uses `.rounded(.up)` or `.rounded(.down)` will now fail loudly.
- **`Calendar.date(from:)` silently overflows invalid dates.** Round-trip identity check is the canonical fix. The pattern: after `date = cal.date(from: DateComponents(...))`, re-extract components and assert they equal the input. Codified in `CalendarDay.init?(iso:)` (commit `0170437`); reusable wherever the codebase parses a calendar-ish string.

### From Batch 2

- **Spec-first found 3 real bugs at the Codable layer.** All three live at the Models ↔ Firestore boundary, the exact surface where "documentation tests" (run-and-paste) would have given green and missed everything. Concrete proof that the spec-first protocol is worth the friction.
- **`Firestore.Decoder` does NOT honor Swift Codable stored-property defaults.** A property declared `var x: Bool = false` will throw `keyNotFound` if the decode source dict omits the key — Swift Codable's synthesized init ignores the default. Pattern fix: explicit `init(from:)` with `decodeIfPresent(...) ?? defaultValue`. Applies to ANY Models struct that declares a default value AND expects legacy docs without the key. The two known sites (Batch 2: `AppUser.shareLibrary` fixed in `74a83a5`; `AppUser.profileComplete` fixed defensively in the same commit). Audit before Batch 6 Repository: enumerate every Models field with a Swift default; verify each has decodeIfPresent coverage.
- **`@DocumentID` / `@ServerTimestamp` round-trip requires a real `DocumentReference`.** No "pure value codec" path exists for these property wrappers outside the live SDK. Batch 2's BaseTestCase scope-expansion (test-only named `FirebaseApp("CaloriestTestsApp")` + `MemoryCacheSettings`) is the documented pattern; `replacingServerTimestampSentinels(_:)` substitutes `NSNull` for sentinels before decode. The string-matching on type names (`String(describing: type(of: value)).contains("ServerTimestamp")`) is fragile against Firebase SDK type renames — flag for hardening when the next Firebase major upgrade lands.
- **The defensive `"snack" → .other` shim contract MUST be tested end-to-end.** `CaloriestShared/.../Meal.swift:17`'s `case "other", "snack": self = .other` is the protection against pre-rename Firestore docs. The Batch 2 test `DiaryEntryCodableTests.test_diaryEntry_decode_acceptsLegacyMealSnack_asOther_defensiveShim` codifies it; a future "let's clean up that case" PR will now fail loudly and force the conversation.
- **OFF API fallback-ladder spec is fragile in production code.** `OFFProduct.resolvedDisplayName()` swapping `productName` and `productNameEn` is a textbook off-by-one in conditional ordering — the kind of bug spec-first thinking catches and run-and-paste documentation-testing misses. Locale-prefixed `product_name_{deviceLocale}` is missing entirely; deferred as a separate fix.

### From Batch 3

- **Mocks injected into `@Observable nonisolated` VMs MUST be `final nonisolated class`.** Otherwise SE-0466's `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` makes the mock implicitly `@MainActor`; when the nonisolated VM deinits inside an `@MainActor` XCTest method and releases its `let repo: SomeProtocol` reference, the MainActor-hop on mock dealloc trips the same `swiftlang/swift#87316` libmalloc abort (`pointer being freed was not allocated`) that the VM's own `nonisolated` modifier was meant to dodge. Empirically reproduced in this Batch: omitting `nonisolated` from `MockUsernameRepository` crashed 9 of 17 UsernameVM tests with `signal abrt` at deinit; adding it back made them green. Documented in `.claude/skills/caloriest-unit-tests` §5.2 — every mock that conforms to a protocol used by a VM must carry the modifier until Apple ships a fix for `swiftlang/swift#87316`.
- **Test runner crash signature: 0.000-second "started"-then-runner-restart.** When `xcodebuild test` shows a suite of cases with `'started'` but no `'passed'` or `'failed'` line and the runner suddenly restarts mid-suite (`Test Suite 'Selected tests' started at <new time>`), it's a process abort, not an assertion failure. Inspect with `xcrun xcresulttool get test-results tests --path <bundle>.xcresult` — the failure node carries `Test crashed with signal abrt`. The `xcresulttool` JSON walk is the canonical diagnostic when test output is too noisy to read.
- **Tautology-by-polling-loop is a recurring §8a defect.** Round-1 MAJOR 3 (the `as AnyObject as? String` cast) and round-2 MAJOR 1 (the exhaustive-enum `return true` unreachable branch in the polling loop) are two instances of the same antipattern in different shapes: write something that LOOKS like a state-trajectory assertion but actually exercises the type system instead of the production code. Fix pattern: assert the **observed set or sequence** of values (`XCTAssertEqual(Set(observedStates), Set<UsernamePillState>([.empty, .available]))`) rather than walking cases trying to detect an "undefined" one. Two-time defect in one diff — add a §8a anti-pattern entry for `code-reviewer` to flag faster.
- **Production VM properties returning non-optional `0` for "no value yet" violate Firestore's nullable-field contract.** `#VM-1` (`deficitPct: Double` returning `0` for `.maintain`) is the canonical case: when the schema field is `number?` and "absent" is a meaningful value, the VM must surface that absence as `nil`, not as a numerically-valid zero. Pattern audit before Batch 6 (Repository): grep VM computed properties that return `Double` / `Int` / `String` for fields declared `T?` in CLAUDE.md §6.
- **Calendar-drift pre-conditions are the right pattern for VM math worked examples while `OnboardingDraftViewModel.ageYears` reads `Date()` directly.** Until a `DateProvider` seam lands, every test that pins a literal `vm.bmr` / `vm.tdee` / `vm.dailyKcalRaw` against worked-example inputs MUST also assert `vm.ageYears == <expected>` as the first assertion, with a clear failure message ("calendar year has rolled forward — worked example below needs updating"). Headroom in the math (e.g. floor-engagement: 1090 vs 1500 absorbs ±1 yr) protects against false negatives; the pre-condition guard protects against silently characterizing the new drifted values.

### From Batch 4

- **Spec-first found 0 bugs in Networking** — the OFF client and throttle both matched the spec on every assertion. This is the second batch (after Batch 1 Domain) where the protocol's primary value is "lock in the contract" rather than "find a defect". Both layers are pure-logic (no Firebase, no @Observable, no concurrency surprises), so the production code converged on the spec cleanly the first time. Batch 3 (ViewModels) and Batch 2 (Models ↔ Firestore boundary) are still where spec-first found real bugs; future batches at the application-edge tiers should expect a similar yield.
- **`URLProtocol` subclass with `nonisolated(unsafe)` static handler is the canonical Alamofire test seam.** Alamofire's `Session` accepts a `URLSessionConfiguration.protocolClasses` list, so `URLProtocolStub.makeStubbedSession(monitors:)` returns a fully production-equivalent `Session` (real `OFFInterceptor`, real `OFFEventMonitor` if needed) with one swap: the URLProtocol intercepts before the real network. The `nonisolated(unsafe)` on `requestHandler` / `capturedRequests` is gated by an `NSLock`; this is the documented test-only escape per `caloriest-unit-tests` §2.5 and is **not** a violation of CLAUDE.md §3's "default rule: fix the root cause" because the unsafety is contained to test code, isn't reachable from production, and serializes via the lock. Future test authors should reuse `URLProtocolStub` rather than re-inventing per-test stubs.
- **Inline spec literals at the assertion site, not the production constant.** Round-1 code-reviewer MINOR called out two cases where the URL-shape tests asserted `XCTAssertEqual(fieldsItem?.value, OpenFoodFactsClient.productFields, …)` — comparing the captured request against the *production constant*. That's a "expected ≡ value-pulled-from-the-thing-under-test" tautology in disguise: if a future agent corrupts `productFields` (drops `image_small_url`, reorders, types `enrgy-kcal_100g`), both sides change in lockstep and the test still passes. Fix pattern: inline the spec literal as the RHS, keep the production constant only in the production code. The assertion message still cites the spec source. Applied in-batch.
- **Time-dependent tests need a clock-seam refactor before they can be tightened past best-effort jitter tolerance.** `test_reserve_slidingWindow_stampsExpire_perSchema7_6` is currently `window=0.2s + sleep=0.3s` — works on local + CI, but principled fix is the `Clock<Duration>` injection on `SearchThrottle` (now on the hardening track). Same shape as Batch 3's `OnboardingDraftViewModel.ageYears` calendar-drift caveat: any production code reading wall-clock time directly is a future test-flake source, not a present blocker.

## Cross-references

- `.claude/skills/caloriest-unit-tests` — full playbook (read §0 every session)
- `.claude/agents/test-author.md` — agent prompt template (Workflow per task)
- `.claude/agents/code-reviewer.md` §8 + §8a — what gets rejected and why
- CLAUDE.md §12 — testing mandate, framework choice, escape hatch
- CLAUDE.md §13.3 — pre-action verification (WebSearch, plan-before-edit, local verification)
- CLAUDE.md §14 — commit workflow (`code-reviewer` is the gate; APPROVE → commit)
