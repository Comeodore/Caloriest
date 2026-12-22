import os
import XCTest
@testable import Caloriest

@MainActor
final class EditEntryViewModelTests: BaseTestCase {

    private func makeEntry(
        id: String = "entry-1",
        grams: Double = 100,
        cachedMacros: CachedMacros = CachedMacros(kcal: 200, p: 10, f: 5, c: 25),
        name: String = "Mock Food",
        foodId: String? = "foods/food-1"
    ) -> DiaryEntry {
        var entry = DiaryEntry.makeMock(
            foodId: foodId,
            grams: grams,
            cachedMacros: cachedMacros,
            name: name
        )
        entry.id = id
        return entry
    }

    func test_init_recoversPer100g_fromGramsAndCachedMacros_perCLAUDE_md_s6() {
        XCTContext.runActivity(named: "Entry grams=150 kcal=300 → per100g.kcal = 300 × (100/150) = 200") { _ in
            let entry = makeEntry(grams: 150, cachedMacros: CachedMacros(kcal: 300, p: 15, f: 7, c: 37))
            let vm = EditEntryViewModel(
                entry: entry,
                diaryRepository: MockDiaryRepository(),
                foodRepository: MockFoodRepository()
            )

            XCTAssertEqual(vm.per100g.kcal, 200.0, accuracy: 0.5,
                           "CLAUDE.md §6 DiaryEntry.cachedMacros stores absolute macros for the logged grams. " +
                               "per100g recovery is cachedMacros × (100 / grams) = 300 × (100/150) = 200. " +
                               "Mutant caught: if recovery were skipped, per100g.kcal would equal 300 (the raw cached value).")
            XCTAssertEqual(vm.per100g.p, 10.0, accuracy: 0.1,
                           "per100g.p = 15 × (100/150) = 10. Mutation: wrong factor direction (×grams/100 instead of ×100/grams).")
        }
    }

    func test_computedMacros_scalesWithGrams_perCLAUDE_md_s7_2_4() {
        XCTContext.runActivity(named: "Entry grams=150 kcal=300; set grams=200 → kcal = per100g × 200/100 = 400") { _ in
            let entry = makeEntry(grams: 150, cachedMacros: CachedMacros(kcal: 300, p: 15, f: 7, c: 37))
            let vm = EditEntryViewModel(
                entry: entry,
                diaryRepository: MockDiaryRepository(),
                foodRepository: MockFoodRepository()
            )
            vm.setGrams(200)

            XCTAssertEqual(vm.computedMacros.kcal, 400.0, accuracy: 0.5,
                           "CLAUDE.md §7.2.4 PortionViewModel.computedMacros pattern: grams/100 × per100g. " +
                               "per100g.kcal = 200 (recovered above); 200 × (200/100) = 400. " +
                               "Mutant: returning per100g directly instead of scaling → would return 200 not 400.")
        }
    }

    func test_computedMacros_at100grams_equalsRecoveredPer100g_perSkillContract() {
        XCTContext.runActivity(named: "Entry grams=250 kcal=500; at grams=100 computedMacros.kcal == per100g.kcal = 200") { _ in
            let entry = makeEntry(grams: 250, cachedMacros: CachedMacros(kcal: 500, p: 20, f: 10, c: 60))
            let vm = EditEntryViewModel(
                entry: entry,
                diaryRepository: MockDiaryRepository(),
                foodRepository: MockFoodRepository()
            )
            vm.setGrams(100)

            XCTAssertEqual(vm.computedMacros.kcal, vm.per100g.kcal, accuracy: 0.1,
                           "At 100 g, computedMacros must equal per100g (factor = 100/100 = 1.0). " +
                               "Mutant: if factor is grams×100 instead of grams/100 this diverges massively.")
        }
    }

    func test_canSave_isFalse_whenGramsIsZero_perSkillContract() {
        XCTContext.runActivity(named: "grams=0 → canSave == false") { _ in
            let entry = makeEntry(grams: 1, name: "Food")
            let vm = EditEntryViewModel(
                entry: entry,
                diaryRepository: MockDiaryRepository(),
                foodRepository: MockFoodRepository()
            )
            vm.setGramsFromText(0)

            XCTAssertFalse(vm.canSave,
                           "CLAUDE.md EditEntryViewModel.canSave: grams >= 1 is required. " +
                               "Mutant: if threshold is `>= 0` the user could save 0 g — wrong.")
        }
    }

    func test_canSave_isFalse_whenNameIsWhitespaceOnly_perSkillContract() {
        XCTContext.runActivity(named: "name='   ' → canSave == false") { _ in
            let entry = makeEntry(grams: 100, name: "Food")
            let vm = EditEntryViewModel(
                entry: entry,
                diaryRepository: MockDiaryRepository(),
                foodRepository: MockFoodRepository()
            )
            vm.name = "   "

            XCTAssertFalse(vm.canSave,
                           "CLAUDE.md EditEntryViewModel.canSave: trimmed name must be non-empty. " +
                               "Mutant: if trim is omitted, whitespace-only passes → wrong.")
        }
    }

    func test_canSave_isTrue_whenGramsAtMinimumAndNameNonEmpty_perSkillContract() {
        XCTContext.runActivity(named: "grams=1 name='X' → canSave == true") { _ in
            let entry = makeEntry(grams: 1, name: "Food")
            let vm = EditEntryViewModel(
                entry: entry,
                diaryRepository: MockDiaryRepository(),
                foodRepository: MockFoodRepository()
            )
            vm.setGrams(1)
            vm.name = "X"

            XCTAssertTrue(vm.canSave,
                          "At the minimum boundary (grams=1, non-empty name) canSave must be true. " +
                              "Mutant: threshold `>= 2` would wrongly reject grams=1.")
        }
    }

    func test_commit_nameUnchanged_doesNotCallRenameEverywhere_perSkillContract() async {
        XCTContext.runActivity(named: "name unchanged → applyIdentityEdit NOT called") { _ in }
        let diaryRepo = MockDiaryRepository()
        let foodRepo = MockFoodRepository()
        let entry = makeEntry(id: "e1", grams: 100, name: "Oats", foodId: "foods/f1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: diaryRepo, foodRepository: foodRepo)

        vm.setGrams(150)

        let committed = await vm.commit(uid: "uid-1")

        XCTAssertTrue(committed, "commit should succeed when canSave is satisfied.")
        XCTAssertEqual(diaryRepo.updateEntryCallCount, 1,
                       "updateEntry must be called exactly once. " +
                           "Mutant: missing the call entirely → diary not updated.")
        XCTAssertEqual(diaryRepo.updateEntryLastId, "e1",
                       "updateEntry receives the original entryId. " +
                           "Mutant: passing wrong id → wrong Firestore document updated.")
        XCTAssertEqual(foodRepo.applyIdentityEditCallCount, 0,
                       "CLAUDE.md §6 'applyIdentityEdit only when identity changed AND foodId present'. " +
                           "Mutant: calling applyIdentityEdit unconditionally would pollute other diary entries.")
    }

    func test_commit_nameChanged_withFoodId_callsRenameEverywhere_perSkillContract() async {
        XCTContext.runActivity(named: "name changed + foodId → applyIdentityEdit called") { _ in }
        let diaryRepo = MockDiaryRepository()
        let foodRepo = MockFoodRepository()
        let entry = makeEntry(id: "e1", grams: 100, name: "Oats", foodId: "foods/f1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: diaryRepo, foodRepository: foodRepo)

        vm.name = "Rolled Oats"

        let committed = await vm.commit(uid: "uid-1")

        XCTAssertTrue(committed)
        XCTAssertEqual(diaryRepo.updateEntryCallCount, 1,
                       "updateEntry must still be called when name changes.")
        XCTAssertEqual(foodRepo.applyIdentityEditCallCount, 1,
                       "CLAUDE.md §6 EditEntryViewModel.commit: name changed AND foodId present → applyIdentityEdit. " +
                           "Mutant: omitting applyIdentityEdit call would leave Food doc and other diary entries with stale name.")
        XCTAssertEqual(foodRepo.applyIdentityEditLastFoodIdPath, "foods/f1",
                       "applyIdentityEdit receives the original foodIdPath (with 'foods/' prefix). " +
                           "Mutant: passing bare id → applyIdentityEdit strips prefix, would operate on wrong path.")
        XCTAssertEqual(foodRepo.applyIdentityEditLastName, "Rolled Oats",
                       "applyIdentityEdit receives the trimmed new name. " +
                           "Mutant: passing originalName → rename is a no-op.")
    }

    func test_commit_nameChanged_withoutFoodId_doesNotCallRenameEverywhere_perSkillContract() async {
        XCTContext.runActivity(named: "name changed but foodId nil → applyIdentityEdit NOT called") { _ in }
        let diaryRepo = MockDiaryRepository()
        let foodRepo = MockFoodRepository()
        var entry = makeEntry(id: "e1", grams: 100, name: "Oats", foodId: nil)
        entry.foodId = nil
        let vm = EditEntryViewModel(entry: entry, diaryRepository: diaryRepo, foodRepository: foodRepo)

        vm.name = "Rolled Oats"

        let committed = await vm.commit(uid: "uid-1")

        XCTAssertTrue(committed)
        XCTAssertEqual(foodRepo.applyIdentityEditCallCount, 0,
                       "CLAUDE.md §6 'AND foodId present' — no foodId means there is no Food doc to edit. " +
                           "Mutant: calling applyIdentityEdit unconditionally would throw because the food doc doesn't exist.")
    }

    func test_commit_updateEntryReceivesComputedMacros_perSkillContract() async {
        XCTContext.runActivity(named: "grams changed → updateEntry receives recomputed cachedMacros") { _ in }
        let diaryRepo = MockDiaryRepository()
        let foodRepo = MockFoodRepository()
        let entry = makeEntry(id: "e1", grams: 100, cachedMacros: CachedMacros(kcal: 200, p: 10, f: 5, c: 25))
        let vm = EditEntryViewModel(entry: entry, diaryRepository: diaryRepo, foodRepository: foodRepo)

        vm.setGrams(200)

        _ = await vm.commit(uid: "uid-1")

        let savedMacros = diaryRepo.updateEntryLastMacros
        XCTAssertNotNil(savedMacros)
        XCTAssertEqual(savedMacros?.kcal ?? 0, 400.0, accuracy: 0.5,
                       "CLAUDE.md §6 cachedMacros stores absolute macros for the logged grams. " +
                           "per100g.kcal = 200, grams = 200 → kcal = 200 × (200/100) = 400. " +
                           "Mutant: passing the original 200 kcal instead of recomputed 400 → wrong diary kcal.")
    }

    func test_setGrams_clampsAtMaximum_perSkillContract() {
        XCTContext.runActivity(named: "setGrams(100001) → grams = maxGrams(99999)") { _ in }
        let vm = EditEntryViewModel(
            entry: makeEntry(grams: 100),
            diaryRepository: MockDiaryRepository(),
            foodRepository: MockFoodRepository()
        )

        vm.setGrams(100001)

        XCTAssertEqual(vm.grams, EditEntryViewModel.maxGrams,
                       "Plan §B: EditEntryViewModel.maxGrams changed from 2000 to 99999; values above are clamped. " +
                           "Mutant: no upper clamp → grams could be 100001 and push kcal wildly high.")
    }

    func test_setGrams_clampsAtMinimum_perSkillContract() {
        XCTContext.runActivity(named: "setGrams(0) → grams = 1 (minGrams)") { _ in }
        let vm = EditEntryViewModel(
            entry: makeEntry(grams: 100),
            diaryRepository: MockDiaryRepository(),
            foodRepository: MockFoodRepository()
        )

        vm.setGrams(0)

        XCTAssertEqual(vm.grams, EditEntryViewModel.minGrams,
                       "EditEntryViewModel.minGrams = 1; values below clamp up. " +
                           "Mutant: no lower clamp → grams = 0 passes, computedMacros.kcal = 0 always.")
    }

    func test_setGrams_decimalGrams100point5_roundTrip_perSkillContract() {
        XCTContext.runActivity(named: "setGrams(100.5) → grams == 100.5") { _ in }
        let vm = EditEntryViewModel(
            entry: makeEntry(grams: 100),
            diaryRepository: MockDiaryRepository(),
            foodRepository: MockFoodRepository()
        )

        vm.setGrams(100.5)

        XCTAssertEqual(vm.grams, 100.5, accuracy: 0.001,
                       "Plan §B: grams is Double — 100.5 survives setGrams without truncation. " +
                           "Mutant: Int(100.5) = 100 → losing the 0.5 decimal, computedMacros under-reports.")
    }

    func test_computedMacros_fractionalGrams_correctScaling_perSkillContract() {
        XCTContext.runActivity(named: "Entry kcal=200/100g; setGrams(100.5) → computedMacros.kcal = 201.0") { _ in }
        let entry = makeEntry(grams: 100, cachedMacros: CachedMacros(kcal: 200, p: 10, f: 5, c: 25))
        let vm = EditEntryViewModel(
            entry: entry,
            diaryRepository: MockDiaryRepository(),
            foodRepository: MockFoodRepository()
        )

        vm.setGrams(100.5)

        XCTAssertEqual(vm.computedMacros.kcal, 201.0, accuracy: 0.01,
                       "Plan §B one-decimal: per100g.kcal = 200; setGrams(100.5) → 200 × (100.5/100) = 201.0 kcal. " +
                           "Mutant: grams truncated to Int(100) → 200 × (100/100) = 200.0 (misses the 0.5 g contribution).")
    }

    func test_commit_repoThrows_returnsFalse_setsError_perSkillContract() async {
        XCTContext.runActivity(named: "repo throws → commit returns false + saveError set") { _ in }
        let diaryRepo = MockDiaryRepository()
        diaryRepo.updateEntryHandler = { _, _, _, _, _, _ in
            throw NSError(domain: "test", code: 500)
        }
        let entry = makeEntry(id: "e1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: diaryRepo, foodRepository: MockFoodRepository())

        let committed = await vm.commit(uid: "uid-1")

        XCTAssertFalse(committed,
                       "When updateEntry throws, commit must return false so the sheet stays open. " +
                           "Mutant: always returning true would dismiss the sheet on error, hiding the failure.")
        XCTAssertNotNil(vm.saveError,
                        "saveError must be set after failure so the View can surface an error state.")
    }

    func test_loadPortion_foodFound_fillsPortionTextAndCommittedPortion_setsReady() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 250) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)

        await vm.loadPortion(uid: "u1")

        XCTAssertEqual(vm.portionLoad, .ready,
                       "Portion feature spec: loadPortion via fetchFood — a found doc transitions portionLoad to " +
                           ".ready. Catches: the state staying .loading or being set to .unavailable on success.")
        XCTAssertEqual(vm.portionText, "250",
                       "loadPortion fills portionText from the fetched Food's defaultServingG (clamped, " +
                           "oneDecimal-formatted). Catches: portionText staying empty after a successful fetch.")
        XCTAssertEqual(vm.committedPortion, 250,
                       "committedPortion is seeded alongside portionText on a successful load. " +
                           "Catches: committedPortion staying nil, which would make portionChanged report a false " +
                           "positive on an untouched field.")
    }

    func test_loadPortion_foodMissing_setsUnavailable_doesNotFillPortionText() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in nil }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)

        await vm.loadPortion(uid: "u1")

        XCTAssertEqual(vm.portionLoad, .unavailable,
                       "Portion feature spec: 'missing doc → .unavailable'. Catches: a nil Food result being " +
                           "mistaken for .ready with an empty portion.")
        XCTAssertEqual(vm.portionText, "",
                       "A missing Food doc must leave portionText untouched (still empty) — no fabricated value. " +
                           "Catches: portionText being filled with a default like \"100\" despite no Food found.")
    }

    func test_loadPortion_repositoryThrows_setsUnavailable() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in throw NSError(domain: "test", code: 1) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)

        await vm.loadPortion(uid: "u1")

        XCTAssertEqual(vm.portionLoad, .unavailable,
                       "Portion feature spec: 'thrown error → .unavailable'. Catches: an uncaught throw crashing the " +
                           "async load instead of degrading gracefully to .unavailable.")
    }

    func test_loadPortion_suppressedWhenPortionAlreadyEdited_preservesUserText() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 250) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        vm.setPortionText("99999")

        await vm.loadPortion(uid: "u1")

        XCTAssertEqual(vm.portionText, "99999",
                       "Portion feature spec: 'the async fill is suppressed when the user already edited the " +
                           "portion field (portionEdited)' — the fetched 250 must NOT overwrite the user's typed " +
                           "99999. Catches: the portionEdited guard being ignored, clobbering in-flight user input.")
        XCTAssertEqual(vm.portionLoad, .ready,
                       "Even when the text-fill is suppressed, portionLoad still transitions to .ready — the fetch " +
                           "itself succeeded. Catches: the portionEdited guard being applied too broadly and " +
                           "leaving portionLoad stuck at .loading forever.")
        XCTAssertNil(vm.committedPortion,
                     "committedPortion must also stay untouched (nil, its init default) since the user never " +
                         "explicitly committed a value. Catches: committedPortion being seeded from the fetch " +
                         "despite the suppression.")
    }

    func test_commitPortionText_150000_clampsTo99999_returnsTrue() {
        let vm = EditEntryViewModel(
            entry: makeEntry(grams: 100),
            diaryRepository: MockDiaryRepository(),
            foodRepository: MockFoodRepository()
        )
        vm.setPortionText("150000")

        let wasClamped = vm.commitPortionText()

        XCTAssertTrue(wasClamped,
                      "Portion feature spec: commitPortionText(\"150000\") clamps to 99999 and reports true. " +
                          "Catches: the clamped-vs-raw comparison being dropped, always returning false.")
        XCTAssertEqual(vm.committedPortion, 99999,
                       "commitPortionText commits the clamped 99999, not the raw 150000.")
    }

    func test_commitPortionText_100_noClamp_returnsFalse() {
        let vm = EditEntryViewModel(
            entry: makeEntry(grams: 100),
            diaryRepository: MockDiaryRepository(),
            foodRepository: MockFoodRepository()
        )
        vm.setPortionText("100")

        let wasClamped = vm.commitPortionText()

        XCTAssertFalse(wasClamped,
                       "commitPortionText(\"100\") is within [1, 99999] → not clamped, returns false.")
        XCTAssertEqual(vm.committedPortion, 100,
                       "commitPortionText(\"100\") commits exactly 100.")
    }

    func test_commitPortionText_below1_revertsToPreviousCommitted_returnsTrue() {
        let vm = EditEntryViewModel(
            entry: makeEntry(grams: 100),
            diaryRepository: MockDiaryRepository(),
            foodRepository: MockFoodRepository()
        )
        vm.setPortionText("0")

        let wasRejected = vm.commitPortionText()

        XCTAssertTrue(wasRejected,
                      "Post-review contract (owner round 3): invalid portion input REVERTS instead of clamping to " +
                          "1. commitPortionText(\"0\") still returns true (the 'rejected or snapped' pulse), but the " +
                          "meaning changed to a revert to the previous committed value. " +
                          "Catches: reverting to the old clamp-to-1 behavior for below-min input.")
        XCTAssertNil(vm.committedPortion,
                     "Post-review spec: 'committed value untouched.' This VM never had a committed portion (no " +
                         "loadPortion call, no prior commit) — committedPortion stays nil, and must never become 1. " +
                         "Catches: committedPortion being set to the old clamp floor (1).")
        XCTAssertEqual(vm.portionText, "",
                       "The displayed text reverts to the previous committed value — nil here, so the field goes " +
                           "back to empty, not to the clamped floor (\"1\"). Catches: portionText being snapped to " +
                           "\"1\".")
    }

    func test_portionChanged_falseBeforePortionLoadReady_evenIfTextEdited() {
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: MockFoodRepository())
        vm.setPortionText("300")

        XCTAssertFalse(vm.portionChanged,
                       "Portion feature spec: 'portion write is skipped when state never reached .ready' — " +
                           "portionChanged gates on portionLoad == .ready. Since loadPortion was never called, " +
                           "portionLoad is still .loading, so portionChanged must be false regardless of the " +
                           "300-vs-nil text delta. Catches: portionChanged omitting the portionLoad == .ready gate.")
    }

    func test_portionChanged_trueAfterReadyAndTextDiffers() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")

        vm.setPortionText("200")

        XCTAssertTrue(vm.portionChanged,
                      "Once portionLoad == .ready (originalPortion=100 loaded) and the user edits to 200, " +
                          "portionChanged must be true. Catches: portionChanged comparing against the wrong " +
                          "baseline or never becoming true after a real edit.")
    }

    func test_commit_updateEntryThrows_skipsPortionWrite_andReturnsFalse() async {
        let diaryRepo = MockDiaryRepository()
        diaryRepo.updateEntryHandler = { _, _, _, _, _, _ in throw NSError(domain: "test", code: 500) }
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: diaryRepo, foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("200")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertFalse(committed,
                       "Portion feature spec: an updateEntry failure keeps the error surface — commit must return " +
                           "false.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 0,
                       "Portion feature spec: 'updateEntry failure keeps the error surface and skips the portion " +
                           "write' — the portion write must never fire when the diary update itself failed, proving " +
                           "the portion write is gated to run only after updateEntry succeeds. " +
                           "Catches: the portion write firing unconditionally regardless of the updateEntry outcome.")
    }

    func test_commit_portionCleared_afterReady_persistsGramsNil_delete() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 200) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed,
                      "Clearing the portion field must not fail the overall commit.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 1,
                       "Portion feature spec: 'clearing the field persists grams: nil (delete)' — the write must " +
                           "still happen (callCount 1 distinguishes this from 'never called').")
        XCTAssertNil(foodRepo.updateDefaultServingLastGrams,
                     "The persisted grams value must be nil — an empty portionText resolves to nil, signalling a " +
                         "delete of the stored default serving. Catches: an empty field being coerced to 0 or to " +
                         "the previous value instead of nil.")
        XCTAssertEqual(foodRepo.updateDefaultServingLastFoodIdPath, "foods/food-1",
                       "updateDefaultServing receives the entry's foodId untouched.")
    }

    func test_commit_portionWriteThrows_stillReturnsOverallSuccess() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        struct MetadataError: Error, LocalizedError {
            var errorDescription: String? {
                "metadata write failed"
            }
        }
        foodRepo.updateDefaultServingHandler = { _, _, _ in throw MetadataError() }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("300")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed,
                      "Portion feature spec: 'portion-write failure still returns overall success' — a thrown " +
                          "updateDefaultServing must not fail commit(). Catches: the metadata error propagating and " +
                          "flipping the overall result to false after the diary entry was already saved.")
        XCTAssertNil(vm.saveError,
                     "The swallowed portion-write error must not surface as saveError — that surface is reserved " +
                         "for updateEntry/applyIdentityEdit failures. Catches: the portion error leaking into " +
                         "saveError and confusing the user about which write actually failed.")
    }

    func test_commit_portionLoadNeverReady_skipsPortionWrite_commitStillSucceeds() async {
        let foodRepo = MockFoodRepository()
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        vm.setPortionText("300")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed,
                      "Commit must still succeed via updateEntry even though the portion field was never loaded.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 0,
                       "Portion feature spec: 'portion write is skipped when state never reached .ready' — since " +
                           "loadPortion was never called, portionLoad stays .loading, so portionChanged is false and " +
                           "the write must never fire despite the edited text. " +
                           "Catches: the portion write firing off the raw text edit without checking portionLoad.")
    }

    func test_commit_portionChangedAndReady_callsUpdateDefaultServing_withLiveClampedGrams() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("150000")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed, "Commit succeeds on the happy path.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 1,
                       "A ready, changed portion must trigger exactly one updateDefaultServing call.")
        XCTAssertEqual(foodRepo.updateDefaultServingLastGrams ?? -1, 99999, accuracy: 0.001,
                       "updateDefaultServing receives the clamped live value (PortionClamp.portion.clamp(150000)=99999), " +
                           "not the raw 150000. Catches: the unclamped value leaking into the Firestore write.")
        XCTAssertEqual(foodRepo.updateDefaultServingLastFoodIdPath, "foods/food-1",
                       "updateDefaultServing receives the entry's foodId untouched.")
    }

    func test_portionChanged_falseWhenReadyButNeverEdited_evenWhenDisplayTextDiffersFromStoredServing() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 150000) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)

        await vm.loadPortion(uid: "u1")

        XCTAssertFalse(vm.portionChanged,
                       "NEW GATE (post-review): portionChanged now requires 'portionEdited' FIRST. loadPortion " +
                           "seeded the CLAMPED display text (\"99999\") from the true stored serving (150000), so the " +
                           "live resolvedPortion (99999) differs from originalPortion (150000) — under the OLD contract " +
                           "(portionLoad == .ready && !sameGrams(...), no edited gate) this would have reported " +
                           "changed=true purely from clamp-vs-stored drift, with no user action at all. " +
                           "Catches: portionChanged reverting to the old two-term expression without the " +
                           "portionEdited && guard.")
    }

    func test_commit_portionNeverEdited_afterReadyWithStoredServingAboveCap_doesNotPersistTruncatedValue() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 150000) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed,
                      "Saving unrelated fields (name/grams unchanged here) must still succeed via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 0,
                       "NEW GATE (post-review): 'an untouched portion field never persists.' Opening the screen for " +
                           "a food with defaultServingG=150000 seeds the display text clamped to 99999; saving WITHOUT " +
                           "ever touching the portion field must never call updateDefaultServing — otherwise every " +
                           "unrelated save (e.g. just fixing a typo in the name) would silently truncate the user's " +
                           "150000 g serving down to 99999 in Firestore. Catches: persistPortionEdit firing off " +
                           "portionLoad == .ready && !sameGrams(...) alone, without requiring portionEdited.")
    }

    func test_showsPortionControls_whileLoading_isFalse() {
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: MockFoodRepository())

        XCTAssertFalse(vm.showsPortionControls,
                       "Post-review spec: showsPortionControls is true ONLY in .ready (was also true during " +
                           ".loading). A freshly-initialized VM with a non-empty foodId starts in .loading, before " +
                           "loadPortion ever resolves — the portion row must stay hidden until data actually " +
                           "arrives. Catches: showsPortionControls reverting to 'portionLoad != .unavailable', which " +
                           "would show an empty/misleading portion row during the fetch.")
    }

    func test_showsPortionControls_whenReady_isTrue() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)

        await vm.loadPortion(uid: "u1")

        XCTAssertTrue(vm.showsPortionControls,
                      "Once loadPortion resolves a found Food doc, portionLoad becomes .ready and the portion row " +
                          "must show. Catches: showsPortionControls never becoming true, hiding the row forever.")
    }

    func test_showsPortionControls_whenUnavailable_isFalse() {
        var entry = makeEntry(id: "e1", foodId: "foods/food-1")
        entry.foodId = nil
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: MockFoodRepository())

        XCTAssertFalse(vm.showsPortionControls,
                       "An entry with no foodId starts (and stays) .unavailable — the portion row must never show. " +
                           "Catches: showsPortionControls returning true for any non-.loading state.")
    }

    func test_commit_returnsSuccess_beforePortionWriteCompletes_thenWriteLandsAfterRelease() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let gateIsBlockingLock = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)
        let gateOpenLock = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)
        let commitReturned = OSAllocatedUnfairLock<Bool>(initialState: false)
        foodRepo.updateDefaultServingHandler = { _, _, _ in
            await withCheckedContinuation { (openWait: CheckedContinuation<Void, Never>) in
                gateOpenLock.withLock { $0 = openWait }
                gateIsBlockingLock.withLock { $0 }?.resume()
            }
        }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("150")

        let commitTask = Task {
            let result = await vm.commit(uid: "u1")
            commitReturned.withLock { $0 = true }
            return result
        }

        await withCheckedContinuation { (blockSignal: CheckedContinuation<Void, Never>) in
            gateIsBlockingLock.withLock { $0 = blockSignal }
        }

        XCTAssertTrue(
            commitReturned.withLock { $0 },
            "Delta-1 spec: 'fire-and-forget portion persist' — commit(uid:) must have already RETURNED by the time " +
                "the portion-persist handler reaches its blocking point. Catches: commit()/startPortionPersist " +
                "reverting to awaiting the write inline, which would leave commitReturned still false here."
        )

        let result = await commitTask.value
        XCTAssertTrue(result, "commit succeeds via updateEntry regardless of the still-pending portion write.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 1,
                       "Sanity: the handler DID get invoked (it's what we gated) — it just hasn't returned yet.")

        gateOpenLock.withLock { $0 }?.resume()
        await vm.portionPersistTask?.value

        XCTAssertEqual(foodRepo.updateDefaultServingLastFoodIdPath, "foods/food-1",
                       "After release, the fire-and-forget task completes and the write landed with the right " +
                           "foodIdPath.")
        XCTAssertEqual(foodRepo.updateDefaultServingLastGrams ?? -1, 150, accuracy: 0.001,
                       "...and with the live clamped grams (150).")
    }

    func test_portionPersistTask_nilWhenNothingChanged() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")

        _ = await vm.commit(uid: "u1")

        XCTAssertNil(
            vm.portionPersistTask,
            "Delta-1 spec: portionPersistTask must be nil when nothing changed — an untouched portion field must " +
                "never spawn a write task at all. Catches: startPortionPersist(uid:) spawning a Task unconditionally " +
                "even when portionChanged is false."
        )
    }

    func test_portionPersistTask_nonNilWhenEditPersisted() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("200")

        _ = await vm.commit(uid: "u1")

        XCTAssertNotNil(
            vm.portionPersistTask,
            "Delta-1 spec: an edit that actually changes the portion must spawn the fire-and-forget task."
        )
        await vm.portionPersistTask?.value
    }

    func test_portionPersistTask_survivesVMDeallocation_writeStillLands() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 100) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        var vm: EditEntryViewModel? = EditEntryViewModel(
            entry: entry,
            diaryRepository: MockDiaryRepository(),
            foodRepository: foodRepo
        )
        await vm?.loadPortion(uid: "u1")
        vm?.setPortionText("300")

        _ = await vm?.commit(uid: "u1")
        let task = vm?.portionPersistTask
        XCTAssertNotNil(task, "Sanity precondition: an edit was made, so a task must have been spawned.")

        vm = nil

        await task?.value

        XCTAssertEqual(
            foodRepo.updateDefaultServingCallCount, 1,
            "Delta-1 spec: the portion-persist Task captures plain values + the repository, NEVER self — releasing " +
                "the VM must not lose the in-flight write. Catches: the task closure capturing self (even weakly), " +
                "which would make the write silently vanish once the VM deallocates before the task runs."
        )
        XCTAssertEqual(foodRepo.updateDefaultServingLastFoodIdPath, "foods/food-1",
                       "The write that survives deallocation still carries the right foodIdPath.")
        XCTAssertEqual(foodRepo.updateDefaultServingLastGrams ?? -1, 300, accuracy: 0.001,
                       "...and the right (live clamped) grams.")
    }

    func test_liveVsCommitted_afterLoadReadyAndLiveEdit_committedStaysOriginal_liveReflectsTypedText() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 330) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")

        vm.setPortionText("350")

        XCTAssertEqual(
            vm.committedPortion, 330,
            "Delta-2 spec: 'the row mounts on committedPortion' — committedPortion must stay at the loaded 330 " +
                "until an explicit commitPortionText() call, even after the user types a new value. " +
                "Catches: setPortionText writing straight into committedPortion, collapsing the live/committed " +
                "distinction the display rule depends on."
        )
        XCTAssertEqual(
            vm.resolvedPortion ?? -1, 350, accuracy: 0.001,
            "Delta-2 spec: 'the displayed number is livePortion ?? committed' — resolvedPortion (the live parse of " +
                "portionText) must reflect the just-typed 350, independent of committedPortion. " +
                "Catches: resolvedPortion reading committedPortion instead of the live portionText."
        )
    }

    func test_liveVsCommitted_afterClearingText_resolvedPortionIsNil_committedPortionIntact() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 330) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")

        vm.setPortionText("")

        XCTAssertNil(
            vm.resolvedPortion,
            "Delta-2 spec: clearing the field must resolve to nil live-side (Double(\"\") fails the parse) — the " +
                "view falls back to displaying committedPortion, but that fallback is view-side, not VM-side. " +
                "Catches: resolvedPortion defaulting to 0 or silently reusing committedPortion."
        )
        XCTAssertEqual(
            vm.committedPortion, 330,
            "committedPortion must remain untouched (330) after merely clearing the live text — only " +
                "commitPortionText() may change it. Catches: clearing the field prematurely nil-ing out " +
                "committedPortion before the user confirms."
        )
    }

    func test_revertPortion_atSeededValue_unmarksEdited_noWriteOnCommit() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 330) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("0")

        _ = vm.commitPortionText()

        XCTAssertEqual(vm.portionText, "330",
                       "Post-review bullet 1: 'portion 330, type \"0\" → text 330 back.' The reverted display must " +
                           "be the loaded/committed serving (330), not the old clamp floor.")
        XCTAssertFalse(vm.portionChanged,
                       "Post-review bullet 2: the revert un-marks portionEdited because the reverted value (330) " +
                           "equals the SEEDED value (330). Catches: the un-mark condition being skipped, which " +
                           "would report portionChanged=true for a field that is visually back to its original state.")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed, "Commit succeeds via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 0,
                       "An un-marked, unchanged portion must never trigger a metadata write. " +
                           "Catches: the un-mark logic being cosmetic only, while startPortionPersist still fires " +
                           "off stale internal state.")
    }

    func test_revertPortion_fromEmptySeed_unmarksEdited_noDeleteWriteOnCommit() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: nil) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("0")

        _ = vm.commitPortionText()

        XCTAssertEqual(vm.portionText, "",
                       "Post-review bullet 2: 'empty portion, type \"0\" → text back to empty.' With no loaded " +
                           "serving, committedPortion was never set, so revert falls back to the empty string.")
        XCTAssertNil(vm.committedPortion,
                     "committedPortion must stay nil — the rejected \"0\" must never manufacture a committed value " +
                         "out of an empty field.")
        XCTAssertFalse(vm.portionChanged,
                       "sameGrams(nil, nil) is true (no seed, nothing committed) — the revert un-marks the edit.")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed, "Commit succeeds via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 0,
                       "Post-review bullet 2: 'NO delete write (aborted entry into empty field).' Catches: the " +
                           "un-marked state still being treated as portionChanged=true, which would fire an " +
                           "unwanted grams:nil delete write for a field the user never actually committed.")
    }

    func test_revertPortion_fromSeedAboveCap_unmarksEdited_neverTruncatesStoredServing() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 150000) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        XCTAssertEqual(vm.committedPortion, 99999,
                       "Sanity precondition: loadPortion seeds the CLAMPED 99999, even though the true stored " +
                           "serving is 150000 — this is the exact situation the MAJOR-3 gate exists to protect.")

        vm.setPortionText("0")
        _ = vm.commitPortionText()

        XCTAssertEqual(vm.portionText, "99999",
                       "Post-review bullet 2: 'stored 150000 (seed clamps to 99999), type \"0\" → reverts to 99999.' The " +
                           "revert target is the seeded/committed 99999, never the raw 150000 or the old clamp floor 1.")
        XCTAssertFalse(vm.portionChanged,
                       "sameGrams(99999, seededPortion=clamp(150000)=99999) is true — the revert un-marks the edit.")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed, "Commit succeeds via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 0,
                       "Post-review bullet 2: 'NO write (the 150000 doc survives — this guards the old MAJOR-3 " +
                           "hole).' A rejected '0' round-trip through an above-cap seeded field must never truncate " +
                           "the user's original 150000 g serving down to 99999 in Firestore. " +
                           "Catches: the un-mark logic not covering the above-cap seed case, silently reintroducing " +
                           "the MAJOR-3 hole this whole gate exists to close.")
    }

    func test_revertPortion_afterValidEditCommitted_thenRejected_staysMarkedAndPersistsEditedValue() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 330) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("250")
        _ = vm.commitPortionText()
        XCTAssertEqual(vm.committedPortion, 250,
                       "Sanity precondition: the valid edit 330→250 committed successfully.")

        vm.setPortionText("0")
        let wasRejected = vm.commitPortionText()

        XCTAssertTrue(wasRejected, "The below-min \"0\" is rejected (reverted), same pulse signal as any revert.")
        XCTAssertEqual(vm.portionText, "250",
                       "Post-review bullet 2: 'valid edit 330→250 committed, then rejected \"0\" → reverts to 250.' " +
                           "The revert target is the LAST COMMITTED value (250), not the original seed (330). " +
                           "Catches: revertPortion reverting to the seed instead of the most recent committed value.")
        XCTAssertTrue(vm.portionChanged,
                      "Post-review bullet 2: 'edit STAYS marked (250 ≠ seed 330).' Because the reverted/committed " +
                          "value (250) differs from the seeded value (330), the un-mark condition is false, so the " +
                          "edit stays marked and portionChanged reads true (ready + edited + 250 ≠ seed 330). " +
                          "Catches: the revert always un-marking regardless of whether it actually returned to the " +
                          "seed.")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed, "Commit succeeds via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 1,
                       "Post-review bullet 2: '250 persists on commit.' Because the edit stayed marked, the write " +
                           "must still fire.")
        XCTAssertEqual(foodRepo.updateDefaultServingLastGrams ?? -1, 250, accuracy: 0.001,
                       "The committed 250 (survived the rejected \"0\") is what persists — not 330 (the seed) and " +
                           "not 0/1 (the rejected input).")
    }

    func test_revertThenClear_seed330_edit250_reject0_thenClear_firesExactlyOneDeleteWriteOnCommit() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 330) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("250")
        _ = vm.commitPortionText()
        XCTAssertEqual(vm.committedPortion, 250, "Sanity: the valid edit 330→250 committed.")
        vm.setPortionText("0")
        _ = vm.commitPortionText()
        XCTAssertTrue(vm.portionChanged,
                      "Sanity (already covered): 250 ≠ seed 330, so the revert stays marked and portionChanged " +
                          "reads true.")

        vm.setPortionText("")
        _ = vm.commitPortionText()

        XCTAssertNil(vm.committedPortion,
                     "Untested-path spec: the explicit clear branch (the empty-text guard clause in " +
                         "commitPortionText) sets committedPortion to nil regardless of the prior revert history.")
        XCTAssertTrue(vm.portionChanged,
                      "Untested-path spec: 'committed goes nil WITHOUT the clear branch touching portionEdited' — " +
                          "portionChanged still reads edited && ready && !sameGrams(nil, 330) → true. " +
                          "Catches: the clear branch accidentally un-marking the edit, which would silently " +
                          "swallow the pending delete on commit.")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed, "Commit succeeds via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 1,
                       "Untested-path spec: 'on Save/Add the delete must still fire' — exactly one call, not zero " +
                           "(swallowed) and not more than one (double-fired).")
        XCTAssertNil(foodRepo.updateDefaultServingLastGrams,
                     "The write carries grams: nil — the FieldValue.delete path.")
    }

    func test_revertThenClear_inverseOrder_clearFirst_thenReject0_revertTargetsNil_deleteStillFiresOnce() async {
        let foodRepo = MockFoodRepository()
        foodRepo.fetchFoodHandler = { _, _ in Food.makeMock(defaultServingG: 330) }
        let entry = makeEntry(id: "e1", foodId: "foods/food-1")
        let vm = EditEntryViewModel(entry: entry, diaryRepository: MockDiaryRepository(), foodRepository: foodRepo)
        await vm.loadPortion(uid: "u1")
        vm.setPortionText("250")
        _ = vm.commitPortionText()
        XCTAssertEqual(vm.committedPortion, 250, "Sanity: the valid edit 330→250 committed.")
        vm.setPortionText("")
        _ = vm.commitPortionText()
        XCTAssertNil(vm.committedPortion, "Sanity: the explicit clear commits nil first, before any revert.")

        vm.setPortionText("0")
        _ = vm.commitPortionText()

        XCTAssertEqual(vm.portionText, "",
                       "Inverse-order spec: 'revert targets nil, text stays empty' — revertPortion reads the " +
                           "just-cleared committedPortion (nil), so the reverted display falls back to empty, not " +
                           "the stale 250. Catches: revertPortion caching an earlier committed value.")
        XCTAssertNil(vm.committedPortion,
                     "revertPortion never writes committedPortion — it stays nil exactly as the clear left it.")
        XCTAssertTrue(vm.portionChanged,
                      "sameGrams(nil, seed=330) is false, so the edit stays marked — same as the forward-order case.")

        let committed = await vm.commit(uid: "u1")
        await vm.portionPersistTask?.value

        XCTAssertTrue(committed, "Commit succeeds via updateEntry.")
        XCTAssertEqual(foodRepo.updateDefaultServingCallCount, 1,
                       "Inverse-order spec: 'pending delete not resurrected' — the delete write still fires " +
                           "exactly once, unaffected by the extra revert step performed after the clear.")
        XCTAssertNil(foodRepo.updateDefaultServingLastGrams,
                     "The write still carries grams: nil, not a value resurrected by the revert.")
    }
}
