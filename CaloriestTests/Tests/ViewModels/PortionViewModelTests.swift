import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class PortionViewModelTests: BaseTestCase {

    private let defaultDay = CalendarDay(year: 2026, month: 6, day: 3)

    private func makeVM(
        selected: SelectedFood = SelectedFood.makeMockOwnLibrary(),
        meal: Meal = .breakfast,
        day: CalendarDay? = nil,
        diaryRepo: MockDiaryRepository = MockDiaryRepository(),
        foodRepo: MockFoodRepository = MockFoodRepository()
    ) -> PortionViewModel {
        PortionViewModel(
            selected: selected,
            meal: meal,
            day: day ?? defaultDay,
            diaryRepository: diaryRepo,
            foodRepository: foodRepo
        )
    }

    func test_computedMacros_grams100_equalsExactlyPer100g_perSchema7_2_4() {
        let per100g = CachedMacros(kcal: 362.0, p: 7.0, f: 2.0, c: 76.0)
        let selected = SelectedFood.makeMockOwnLibrary(per100g: per100g, defaultServingG: 100)
        let vm = makeVM(selected: selected)
        vm.grams = 100
        XCTAssertEqual(vm.computedMacros.kcal, 362.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: computedMacros = grams / 100 × per100g. " +
                           "At grams=100, factor=1.0, kcal=362.0. Spec: 'kcal: selected.per100g.kcal * factor'")
        XCTAssertEqual(vm.computedMacros.p, 7.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: at grams=100, p = 7.0 × 1.0 = 7.0")
        XCTAssertEqual(vm.computedMacros.f, 2.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: at grams=100, f = 2.0 × 1.0 = 2.0")
        XCTAssertEqual(vm.computedMacros.c, 76.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: at grams=100, c = 76.0 × 1.0 = 76.0")
    }

    func test_computedMacros_grams50_isHalfOfPer100g_perSchema7_2_4() {
        let per100g = CachedMacros(kcal: 362.0, p: 7.0, f: 2.0, c: 76.0)
        let selected = SelectedFood.makeMockOwnLibrary(per100g: per100g)
        let vm = makeVM(selected: selected)
        vm.grams = 50
        XCTAssertEqual(vm.computedMacros.kcal, 181.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=50 → factor=0.5 → kcal=362.0 × 0.5 = 181.0")
        XCTAssertEqual(vm.computedMacros.p, 3.5, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=50 → p = 7.0 × 0.5 = 3.5")
        XCTAssertEqual(vm.computedMacros.f, 1.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=50 → f = 2.0 × 0.5 = 1.0")
        XCTAssertEqual(vm.computedMacros.c, 38.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=50 → c = 76.0 × 0.5 = 38.0")
    }

    func test_computedMacros_grams200_isDoublePer100g_perSchema7_2_4() {
        let per100g = CachedMacros(kcal: 100.0, p: 10.0, f: 5.0, c: 8.0)
        let selected = SelectedFood.makeMockOwnLibrary(per100g: per100g)
        let vm = makeVM(selected: selected)
        vm.grams = 200
        XCTAssertEqual(vm.computedMacros.kcal, 200.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=200 → factor=2.0 → kcal=100.0 × 2.0 = 200.0")
        XCTAssertEqual(vm.computedMacros.p, 20.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=200 → p = 10.0 × 2.0 = 20.0")
        XCTAssertEqual(vm.computedMacros.f, 10.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=200 → f = 5.0 × 2.0 = 10.0")
        XCTAssertEqual(vm.computedMacros.c, 16.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=200 → c = 8.0 × 2.0 = 16.0")
    }

    func test_computedMacros_gramsArbitraryFraction_perSchema7_2_4() {
        let per100g = CachedMacros(kcal: 547.0, p: 25.0, f: 33.0, c: 38.0)
        let selected = SelectedFood.makeMockOwnLibrary(per100g: per100g)
        let vm = makeVM(selected: selected)
        vm.grams = 150
        let factor = 150.0 / 100.0
        XCTAssertEqual(vm.computedMacros.kcal, 547.0 * factor, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: grams=150 → factor=1.5 → kcal=547.0 × 1.5 = 820.5. " +
                           "Hand-computed: 547 * 1.5 = 820.5")
        XCTAssertEqual(vm.computedMacros.p, 25.0 * factor, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: p = 25.0 × 1.5 = 37.5")
        XCTAssertEqual(vm.computedMacros.f, 33.0 * factor, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: f = 33.0 × 1.5 = 49.5")
        XCTAssertEqual(vm.computedMacros.c, 38.0 * factor, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: c = 38.0 × 1.5 = 57.0")
    }

    func test_init_gramsPrefilledFromDefaultServingG_perSchema7_2_4() {
        let selected = SelectedFood.makeMockOwnLibrary(defaultServingG: 80)
        let vm = makeVM(selected: selected)
        XCTAssertEqual(vm.grams, 80,
                       "CLAUDE.md §7.2.4: 'grams stepper pre-filled with defaultServingG ?? 100'. " +
                           "When defaultServingG=80, grams must initialise to 80.")
    }

    func test_init_gramsPrefilledTo100_whenDefaultServingGNil_perSchema7_2_4() {
        let selected = SelectedFood.makeMockOwnLibrary(defaultServingG: nil)
        let vm = makeVM(selected: selected)
        XCTAssertEqual(vm.grams, 100,
                       "CLAUDE.md §7.2.4: grams defaults to 100 when defaultServingG is nil. " +
                           "Spec: 'grams = Int((selected.defaultServingG ?? 100).rounded())'")
    }

    func test_setGrams_clampsToMin1_perSchema7_2_4() {
        let vm = makeVM()
        vm.setGrams(0)
        XCTAssertEqual(vm.grams, 1,
                       "CLAUDE.md §7.2.4: 'Range 1–2000 g' — grams is clamped to minimum 1. " +
                           "Spec source: 'static let minGrams = 1' in PortionViewModel.")
    }

    func test_setGrams_clampsToMax2000_perSchema7_2_4() {
        let vm = makeVM()
        vm.setGrams(2001)
        XCTAssertEqual(vm.grams, 2000,
                       "CLAUDE.md §7.2.4: 'Range 1–2000 g' — grams is clamped to maximum 2000. " +
                           "Spec source: 'static let maxGrams = 2000' in PortionViewModel.")
    }

    func test_setGrams_above2000_setsSoftCapToast_perSchema7_2_4() {
        let vm = makeVM()
        vm.setGrams(2500)
        XCTAssertTrue(vm.showsSoftCapToast,
                      "CLAUDE.md §7.2.4: 'soft-cap toast above 2000' — setGrams with value > maxGrams must set showsSoftCapToast=true. " +
                          "Spec source: 'if value > Self.maxGrams { showsSoftCapToast = true }'")
    }

    func test_setGrams_inRange_doesNotSetSoftCapToast() {
        let vm = makeVM()
        vm.setGrams(150)
        XCTAssertFalse(vm.showsSoftCapToast,
                       "CLAUDE.md §7.2.4: in-range setGrams must not set showsSoftCapToast")
    }

    func test_setGrams_exactly2000_doesNotSetSoftCapToast() {
        let vm = makeVM()
        vm.setGrams(2000)
        XCTAssertFalse(vm.showsSoftCapToast,
                       "CLAUDE.md §7.2.4: grams=2000 is the boundary — exactly maxGrams does not exceed the cap (> not >=)")
        XCTAssertEqual(vm.grams, 2000,
                       "CLAUDE.md §7.2.4: grams=2000 must not be clamped further")
    }

    func test_canCommit_defaultPrefilledGrams_isTrue_perPortionCtaGate() {
        let vm = makeVM(selected: SelectedFood.makeMockOwnLibrary(defaultServingG: 100))
        XCTAssertTrue(vm.canCommit,
                      "Portion CTA gate: canCommit == grams >= minGrams(1). " +
                          "The amount is pre-filled (100), a valid entry, so the Add CTA is enabled on open.")
    }

    func test_canCommit_afterClearingAmountToEmpty_isFalse_perPortionCtaGate() {
        let vm = makeVM()
        vm.setGramsFromText(0)
        XCTAssertEqual(vm.grams, 0,
                       "setGramsFromText(0) represents a cleared/empty field — grams may be 0 (unlike the " +
                           "stepper path which floors at minGrams=1).")
        XCTAssertFalse(vm.canCommit,
                       "Portion CTA gate: a cleared amount (grams=0 < minGrams) disables the Add CTA. " +
                           "Owner: 'Add must not be active if nothing is entered.'")
    }

    func test_canCommit_afterTypingValidAmount_isTrue_perPortionCtaGate() {
        let vm = makeVM()
        vm.setGramsFromText(0)
        vm.setGramsFromText(150)
        XCTAssertEqual(vm.grams, 150,
                       "setGramsFromText(150) sets a valid amount.")
        XCTAssertTrue(vm.canCommit,
                      "Portion CTA gate: a valid typed amount (grams >= minGrams) enables the Add CTA.")
    }

    func test_setGramsFromText_above2000_clampsAndSetsSoftCap_perSchema7_2_4() {
        let vm = makeVM()
        vm.setGramsFromText(2500)
        XCTAssertEqual(vm.grams, 2000,
                       "CLAUDE.md §7.2.4: 'Range 1–2000 g' — the text path clamps to maxGrams=2000.")
        XCTAssertTrue(vm.showsSoftCapToast,
                      "CLAUDE.md §7.2.4: 'soft-cap toast above 2000' applies on the text-entry path too.")
    }

    func test_commit_ownLibrary_callsAddEntry_perSchema7_2_4() async {
        let diaryRepo = MockDiaryRepository()
        let selected = SelectedFood.makeMockOwnLibrary(foodId: "food-abc")
        let vm = makeVM(selected: selected, meal: .lunch, diaryRepo: diaryRepo)
        vm.grams = 150

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success,
                      "CLAUDE.md §7.2.4: commit(.ownLibrary) must return true on success")
        XCTAssertEqual(diaryRepo.addEntryCallCount, 1,
                       "CLAUDE.md §7.2.4: '.ownLibrary(foodId)' branch calls diaryRepository.addEntry exactly once")
        XCTAssertEqual(diaryRepo.addEntryLastEntry?.meal, .lunch,
                       "CLAUDE.md §7.2.4: the diary entry carries the meal injected at init")
        XCTAssertEqual(diaryRepo.addEntryLastEntry?.grams ?? -1, 150.0, accuracy: 0.001,
                       "CLAUDE.md §7.2.4: the diary entry carries the current grams value")
        XCTAssertEqual(diaryRepo.addEntryLastUid, "uid-test",
                       "CLAUDE.md §7.2.4: uid is forwarded to addEntry")
    }

    func test_commit_ownLibrary_savingFlipsToFalseAfterSuccess() async {
        let diaryRepo = MockDiaryRepository()
        let vm = makeVM(diaryRepo: diaryRepo)

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success)
        XCTAssertFalse(vm.saving,
                       "CLAUDE.md §7.2.4: saving must reset to false after a successful commit")
    }

    func test_commit_ownLibrary_dayFieldIsISO8601_perSchema6() async throws {
        let diaryRepo = MockDiaryRepository()
        let selected = SelectedFood.makeMockOwnLibrary()
        let vm = makeVM(selected: selected, day: CalendarDay(year: 2026, month: 6, day: 3), diaryRepo: diaryRepo)

        _ = await vm.commit(uid: "uid-test")

        let entry = try XCTUnwrap(diaryRepo.addEntryLastEntry)
        XCTAssertEqual(entry.day, "2026-06-03",
                       "CLAUDE.md §6: 'Day field — timezone-safe. Stored as ISO 8601 YYYY-MM-DD'. " +
                           "The VM stamps DiaryEntry.day = day.iso where day is the CalendarDay injected at init. " +
                           "CalendarDay(year:2026,month:6,day:3).iso == '2026-06-03'.")
    }

    func test_commit_ownLibrary_stampsInjectedDay_notToday_perSchema6() async throws {
        let diaryRepo = MockDiaryRepository()
        let selected = SelectedFood.makeMockOwnLibrary()
        let pastDay = CalendarDay(year: 2026, month: 1, day: 2)
        let vm = makeVM(selected: selected, day: pastDay, diaryRepo: diaryRepo)

        _ = await vm.commit(uid: "uid-test")

        let entry = try XCTUnwrap(diaryRepo.addEntryLastEntry)
        XCTAssertEqual(
            entry.day,
            "2026-01-02",
            "CLAUDE.md §6 + §7.2.4: DiaryEntry.day must equal the CalendarDay injected at PortionViewModel.init. " +
                "CalendarDay(year:2026,month:1,day:2).iso == '2026-01-02'. " +
                "Guards the regression where food was written to today regardless of the viewed day."
        )
    }

    func test_commit_ownLibrary_foodIdHasFoodsPrefix_perSchema6() async throws {
        let diaryRepo = MockDiaryRepository()
        let selected = SelectedFood.makeMockOwnLibrary(foodId: "my-food-id")
        let vm = makeVM(selected: selected, diaryRepo: diaryRepo)

        _ = await vm.commit(uid: "uid-test")

        let entry = try XCTUnwrap(diaryRepo.addEntryLastEntry)
        XCTAssertEqual(entry.foodId, "foods/my-food-id",
                       "CLAUDE.md §6 + §7.2.4: diary entry foodId carries relative reference 'foods/{foodId}'. " +
                           "Spec source: PortionViewModel.commit code 'foodId: \"foods/\\(foodId)\"'")
    }

    func test_commit_ownLibrary_throwingDiaryRepo_setsSavingFalseAndCommitError() async {
        let diaryRepo = MockDiaryRepository()
        struct FakeError: Error, LocalizedError {
            var errorDescription: String? {
                "Fake diary error"
            }
        }
        diaryRepo.addEntryHandler = { _, _ in throw FakeError() }
        let vm = makeVM(diaryRepo: diaryRepo)

        let success = await vm.commit(uid: "uid-test")

        XCTAssertFalse(success,
                       "CLAUDE.md §7.2.4: commit returns false when diaryRepository.addEntry throws")
        XCTAssertFalse(vm.saving,
                       "CLAUDE.md §7.2.4: saving resets to false even on error")
        XCTAssertNotNil(vm.commitError,
                        "CLAUDE.md §7.2.4: commitError is set on failure")
    }

    func test_commit_remote_withBarcode_existingInLibrary_callsAddEntryNotMaterialize_perSchema7_2_4() async {
        let diaryRepo = MockDiaryRepository()
        let foodRepo = MockFoodRepository()
        var existingFood = Food.makeMock(name: "Cached Food", barcode: "4820000001234")
        existingFood.id = "existing-food-id"
        foodRepo.findByBarcodeHandler = { _, _ in existingFood }

        let selected = SelectedFood.makeMockRemote(
            slug: "cached-food-slug",
            barcode: "4820000001234",
            name: "Cached Food"
        )
        let vm = makeVM(selected: selected, diaryRepo: diaryRepo, foodRepo: foodRepo)
        vm.grams = 120

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success,
                      "CLAUDE.md §7.2.4 commit .remote: barcode re-check finds the food in the library → addEntry path")
        XCTAssertEqual(diaryRepo.addEntryCallCount, 1,
                       "CLAUDE.md §7.2.4: .remote with existing barcode match calls addEntry (not materializeAndLog)")
        XCTAssertEqual(foodRepo.materializeAndLogCallCount, 0,
                       "CLAUDE.md §7.2.4: materializeAndLog is NOT called when food already in library via barcode re-check. " +
                           "Spec: barcode hit → addEntry path, not materializeAndLog.")
        XCTAssertEqual(diaryRepo.addEntryLastEntry?.foodId, "foods/existing-food-id",
                       "CLAUDE.md §7.2.4: the reused food doc id is used in the diary entry with 'foods/' prefix")
    }

    func test_commit_remote_withBarcode_noLibraryMatch_callsMaterializeAndLog_perSchema7_2_4() async {
        let diaryRepo = MockDiaryRepository()
        let foodRepo = MockFoodRepository()
        foodRepo.findByBarcodeHandler = { _, _ in nil }

        let selected = SelectedFood.makeMockRemote(
            slug: "new-product-slug",
            barcode: "9999999999999",
            name: "New TK Product",
            brand: "TK Brand",
            per100g: CachedMacros(kcal: 421, p: 9, f: 5, c: 84)
        )
        let vm = makeVM(selected: selected, diaryRepo: diaryRepo, foodRepo: foodRepo)
        vm.grams = 80

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success,
                      "CLAUDE.md §7.2.4: .remote with no library match → materializeAndLog path must succeed")
        XCTAssertEqual(foodRepo.materializeAndLogCallCount, 1,
                       "CLAUDE.md §7.2.4: materializeAndLog is called when the barcode is not in the library. " +
                           "Spec source: 'commitRemote → foodRepository.materializeAndLog(food:diaryEntry:uid:)'")
        XCTAssertEqual(diaryRepo.addEntryCallCount, 0,
                       "CLAUDE.md §7.2.4: diaryRepository.addEntry is NOT called on the materialize path " +
                           "(materializeAndLog handles both writes atomically via a single WriteBatch)")
    }

    func test_commit_remote_noLibraryMatch_stampsInjectedDay_notToday_perSchema6() async throws {
        let foodRepo = MockFoodRepository()
        foodRepo.findByBarcodeHandler = { _, _ in nil }

        let selected = SelectedFood.makeMockRemote(slug: "remote-slug", barcode: "9999999999999")
        let pastDay = CalendarDay(year: 2026, month: 1, day: 2)
        let vm = makeVM(selected: selected, day: pastDay, foodRepo: foodRepo)
        vm.grams = 100

        _ = await vm.commit(uid: "uid-test")

        let entry = try XCTUnwrap(foodRepo.materializeAndLogLastDiaryEntry)
        XCTAssertEqual(
            entry.day,
            "2026-01-02",
            "CLAUDE.md §6 + §7.2.4: the diary entry passed to materializeAndLog must carry the CalendarDay injected at init. " +
                "CalendarDay(year:2026,month:1,day:2).iso == '2026-01-02'. " +
                "Guards the regression where food was written to today regardless of the viewed day."
        )
    }

    func test_commit_remote_materializeAndLog_foodSourceIsTkProxy_perSchema7_2_4() async throws {
        let foodRepo = MockFoodRepository()
        foodRepo.findByBarcodeHandler = { _, _ in nil }

        let selected = SelectedFood.makeMockRemote(slug: "tk-slug", barcode: "1234567890123")
        let vm = makeVM(selected: selected, foodRepo: foodRepo)
        vm.grams = 100

        _ = await vm.commit(uid: "uid-test")

        let materializedFood = try XCTUnwrap(foodRepo.materializeAndLogLastFood)
        XCTAssertEqual(materializedFood.source, .tkProxy,
                       "CLAUDE.md §6 + food-data-source.md: food materialised from the proxy carries source:.tkProxy. " +
                           "Spec source: 'Food(source: .tkProxy)' in PortionViewModel.commitRemote.")
    }

    func test_commit_remote_withNilBarcode_skipsLibraryCheck_callsMaterializeAndLog_perSchema7_2_4() async {
        let diaryRepo = MockDiaryRepository()
        let foodRepo = MockFoodRepository()

        let selected = SelectedFood.makeMockRemote(
            slug: "search-only-slug",
            barcode: nil,
            name: "Search-Only Product"
        )
        let vm = makeVM(selected: selected, diaryRepo: diaryRepo, foodRepo: foodRepo)
        vm.grams = 100

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success,
                      "CLAUDE.md §7.2.4: .remote with nil barcode must succeed via materializeAndLog")
        XCTAssertEqual(foodRepo.findByBarcodeCallCount, 0,
                       "CLAUDE.md §7.2.4: nil barcode skips the findByBarcode re-check entirely. " +
                           "Spec source: 'if let barcode, let existing = try await foodRepository.findByBarcode(barcode, uid:)'")
        XCTAssertEqual(foodRepo.materializeAndLogCallCount, 1,
                       "CLAUDE.md §7.2.4: nil-barcode .remote path goes straight to materializeAndLog")
    }

    func test_commit_guardsSaving_preventsDoubleSubmit() async {
        let diaryRepo = MockDiaryRepository()
        diaryRepo.addEntryHandler = { _, _ in
            try await Task.sleep(for: .milliseconds(200))
        }
        let vm = makeVM(diaryRepo: diaryRepo)

        let firstTask = Task { await vm.commit(uid: "uid-test") }
        while !vm.saving {
            await Task.yield()
        }
        let second = await vm.commit(uid: "uid-test")
        let firstResult = await firstTask.value

        XCTAssertTrue(firstResult,
                      "CLAUDE.md §7.2.4: the first commit attempt must succeed")
        XCTAssertFalse(second,
                       "CLAUDE.md §7.2.4: 'guard !saving else { return false }' — a concurrent commit while saving returns false")
        XCTAssertEqual(diaryRepo.addEntryCallCount, 1,
                       "CLAUDE.md §7.2.4: double-submit guard must prevent addEntry from being called twice")
    }

    func test_commit_ownLibrary_liquid_diaryEntryIsLiquidTrue_perSchema6() async throws {
        let diaryRepo = MockDiaryRepository()
        let selected = SelectedFood.makeMockOwnLibrary(foodId: "milk-id", isLiquid: true)
        let vm = makeVM(selected: selected, meal: .breakfast, diaryRepo: diaryRepo)
        vm.grams = 250

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success,
                      "CLAUDE.md §7.2.4: commit(.ownLibrary liquid) must succeed")
        let entry = try XCTUnwrap(diaryRepo.addEntryLastEntry)
        XCTAssertEqual(
            entry.isLiquid,
            true,
            "CLAUDE.md §6 + isLiquid spec: PortionViewModel.commitOwnLibrary must write " +
                "DiaryEntry.isLiquid = selected.isLiquid. " +
                "selected.isLiquid=true → entry.isLiquid must be true. " +
                "Catches: isLiquid hardcoded to nil/false in the DiaryEntry initialisation inside commitOwnLibrary"
        )
    }

    func test_commit_ownLibrary_solid_diaryEntryIsLiquidFalse_perSchema6() async throws {
        let diaryRepo = MockDiaryRepository()
        let selected = SelectedFood.makeMockOwnLibrary(foodId: "oats-id", isLiquid: false)
        let vm = makeVM(selected: selected, meal: .breakfast, diaryRepo: diaryRepo)
        vm.grams = 80

        _ = await vm.commit(uid: "uid-test")

        let entry = try XCTUnwrap(diaryRepo.addEntryLastEntry)
        XCTAssertEqual(
            entry.isLiquid,
            false,
            "CLAUDE.md §6 + isLiquid spec: PortionViewModel.commitOwnLibrary must write " +
                "DiaryEntry.isLiquid = selected.isLiquid. " +
                "selected.isLiquid=false → entry.isLiquid must be false (not nil). " +
                "Catches: ignoring selected.isLiquid and leaving the field nil for solid foods"
        )
    }

    func test_commit_remote_liquid_noLibraryMatch_materializesFood_isLiquidTrue_perSchema7_2_4() async throws {
        let foodRepo = MockFoodRepository()
        foodRepo.findByBarcodeHandler = { _, _ in nil }

        let selected = SelectedFood.makeMockRemote(
            slug: "moloko-slug",
            barcode: "4820000001111",
            name: "Молоко 1%",
            brand: "Галичина",
            per100g: CachedMacros(kcal: 38, p: 3, f: 1, c: 5),
            isLiquid: true
        )
        let vm = makeVM(selected: selected, foodRepo: foodRepo)
        vm.grams = 200

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success,
                      "CLAUDE.md §7.2.4: commit(.remote liquid, no library match) must succeed")
        let materializedFood = try XCTUnwrap(foodRepo.materializeAndLogLastFood)
        XCTAssertEqual(
            materializedFood.isLiquid,
            true,
            "CLAUDE.md §6 + isLiquid spec: PortionViewModel.commitRemote must pass selected.isLiquid " +
                "to the materialized Food. Food.isLiquid must be true for a liquid remote product. " +
                "Catches: Food created with isLiquid hardcoded to nil/false inside commitRemote"
        )
        let diaryEntry = try XCTUnwrap(foodRepo.materializeAndLogLastDiaryEntry)
        XCTAssertEqual(
            diaryEntry.isLiquid,
            true,
            "CLAUDE.md §6 + isLiquid spec: the DiaryEntry passed to materializeAndLog must also have " +
                "isLiquid=true. Catches: entry constructed with nil/false while food is true — inconsistent atomicity"
        )
    }

    func test_commit_remote_liquid_barcodeReuse_diaryEntryIsLiquidTrue_perSchema7_2_4() async throws {
        let diaryRepo = MockDiaryRepository()
        let foodRepo = MockFoodRepository()
        var existingMilk = Food.makeMock(name: "Молоко 1%", barcode: "4820000001111", isLiquid: true)
        existingMilk.id = "milk-library-id"
        foodRepo.findByBarcodeHandler = { _, _ in existingMilk }

        let selected = SelectedFood.makeMockRemote(
            slug: "moloko-slug",
            barcode: "4820000001111",
            name: "Молоко 1%",
            isLiquid: true
        )
        let vm = makeVM(selected: selected, diaryRepo: diaryRepo, foodRepo: foodRepo)
        vm.grams = 250

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success,
                      "CLAUDE.md §7.2.4: commit(.remote liquid, barcode reuse path) must succeed")
        let entry = try XCTUnwrap(diaryRepo.addEntryLastEntry)
        XCTAssertEqual(
            entry.isLiquid,
            true,
            "CLAUDE.md §6 + isLiquid spec: the barcode-reuse path in commitRemote must also write " +
                "DiaryEntry.isLiquid = selected.isLiquid. " +
                "Catches: isLiquid hardcoded to nil in the reuse DiaryEntry initialisation inside commitRemote"
        )
    }

    func test_commit_remote_aiProduct_emojiThreadsIntoMaterializedFood_perSchema6Denormalization() async throws {
        let foodRepo = MockFoodRepository()
        foodRepo.findByBarcodeHandler = { _, _ in nil }

        let selected = SelectedFood.makeMockRemote(
            slug: "gemini-burger",
            barcode: nil,
            name: "Burger",
            brand: "Gemini",
            per100g: CachedMacros(kcal: 225, p: 9.7, f: 14.4, c: 13.7),
            defaultServingG: 278,
            emoji: "🍔"
        )
        let vm = makeVM(selected: selected, foodRepo: foodRepo)
        vm.grams = 278

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success,
                      "CLAUDE.md §7.2.4: commit(.remote AI product) must succeed")
        let materializedFood = try XCTUnwrap(foodRepo.materializeAndLogLastFood)
        XCTAssertEqual(
            materializedFood.emoji,
            "🍔",
            "CLAUDE.md §6 denormalization: emoji must be written to the materialized Food doc. " +
                "Spec: 'Food(emoji: selected.emoji)' in PortionViewModel.commitRemote. " +
                "Catches: emoji: nil in the Food initializer (emoji not threaded from selected to Food)"
        )
    }

    func test_commit_remote_aiProduct_emojiThreadsIntoDiaryEntry_perSchema6Denormalization() async throws {
        let foodRepo = MockFoodRepository()
        foodRepo.findByBarcodeHandler = { _, _ in nil }

        let selected = SelectedFood.makeMockRemote(
            slug: "gemini-burger",
            barcode: nil,
            name: "Burger",
            brand: "Gemini",
            per100g: CachedMacros(kcal: 225, p: 9.7, f: 14.4, c: 13.7),
            defaultServingG: 278,
            emoji: "🍔"
        )
        let vm = makeVM(selected: selected, foodRepo: foodRepo)
        vm.grams = 278

        _ = await vm.commit(uid: "uid-test")

        let diaryEntry = try XCTUnwrap(foodRepo.materializeAndLogLastDiaryEntry)
        XCTAssertEqual(
            diaryEntry.emoji,
            "🍔",
            "CLAUDE.md §6 denormalization: emoji must be written to the DiaryEntry passed to materializeAndLog. " +
                "Spec: 'DiaryEntry(emoji: selected.emoji)' in PortionViewModel.commitRemote. " +
                "Catches: emoji: nil in the DiaryEntry initializer inside commitRemote (emoji denormalized to Food but not to entry)"
        )
    }

    func test_commit_ownLibrary_aiProduct_emojiThreadsIntoDiaryEntry_perSchema6Denormalization() async throws {
        let diaryRepo = MockDiaryRepository()
        let selected = SelectedFood.makeMockOwnLibrary(
            foodId: "ai-food-id",
            name: "Burger",
            emoji: "🍔"
        )
        let vm = makeVM(selected: selected, meal: .dinner, diaryRepo: diaryRepo)
        vm.grams = 150

        let success = await vm.commit(uid: "uid-test")

        XCTAssertTrue(success, "CLAUDE.md §7.2.4: commit(.ownLibrary AI product) must succeed")
        let entry = try XCTUnwrap(diaryRepo.addEntryLastEntry)
        XCTAssertEqual(
            entry.emoji,
            "🍔",
            "CLAUDE.md §6 denormalization: emoji must be written to the DiaryEntry in the ownLibrary commit path. " +
                "Spec: 'DiaryEntry(emoji: selected.emoji)' in PortionViewModel.commitOwnLibrary. " +
                "Catches: emoji: nil in the DiaryEntry initializer inside commitOwnLibrary"
        )
    }

    func test_commit_remote_aiProduct_nilEmoji_materializedFoodEmojiIsNil() async throws {
        let foodRepo = MockFoodRepository()
        foodRepo.findByBarcodeHandler = { _, _ in nil }

        let selected = SelectedFood.makeMockRemote(
            slug: "tk-plain",
            barcode: nil,
            name: "Plain Food",
            emoji: nil
        )
        let vm = makeVM(selected: selected, foodRepo: foodRepo)
        vm.grams = 100

        _ = await vm.commit(uid: "uid-test")

        let materializedFood = try XCTUnwrap(foodRepo.materializeAndLogLastFood)
        XCTAssertNil(
            materializedFood.emoji,
            "CLAUDE.md §6: when selected.emoji is nil (non-AI product), materialized Food.emoji must also be nil. " +
                "Catches: a hardcoded default emoji being written for all foods regardless of source"
        )
    }
}
