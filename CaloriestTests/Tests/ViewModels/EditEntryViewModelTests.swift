import CaloriestShared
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
        XCTContext.runActivity(named: "setGrams(2001) → grams = maxGrams(999)") { _ in }
        let vm = EditEntryViewModel(
            entry: makeEntry(grams: 100),
            diaryRepository: MockDiaryRepository(),
            foodRepository: MockFoodRepository()
        )

        vm.setGrams(2001)

        XCTAssertEqual(vm.grams, EditEntryViewModel.maxGrams,
                       "Plan §B: EditEntryViewModel.maxGrams changed from 2000 to 999; values above are clamped. " +
                           "Mutant: no upper clamp → grams could be 2001 and push kcal wildly high.")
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
}
