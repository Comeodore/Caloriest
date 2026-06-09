import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class QuickAddViewModelTests: BaseTestCase {

    private struct MockError: Error {}

    private let defaultDay = CalendarDay(date: TestDates.fixedNow, timeZone: .current)

    private func makeVM(
        meal: Meal = .breakfast,
        day: CalendarDay? = nil,
        repo: MockFoodRepository = MockFoodRepository()
    ) -> QuickAddViewModel {
        QuickAddViewModel(meal: meal, day: day ?? defaultDay, foodRepository: repo)
    }

    func test_canSave_emptyNameAndZeroKcal_isFalse() {
        let vm = makeVM()
        XCTAssertFalse(
            vm.canSave,
            "CLAUDE.md §7.2.3: canSave = kcal > 0 && name non-empty — both unset must be false"
        )
    }

    func test_canSave_filledNameAndZeroKcal_isFalse() {
        let vm = makeVM()
        vm.name = "Trail mix"
        vm.setKcal(0)
        XCTAssertFalse(
            vm.canSave,
            "CLAUDE.md §7.2.3: kcal == 0 disables Save even with a name"
        )
    }

    func test_canSave_filledNameAndPositiveKcal_isTrue() {
        let vm = makeVM()
        vm.name = "Trail mix"
        vm.setKcal(300)
        XCTAssertTrue(
            vm.canSave,
            "CLAUDE.md §7.2.3: canSave requires kcal > 0 AND a non-empty trimmed name"
        )
    }

    func test_canSave_whitespaceOnlyName_isFalse() {
        let vm = makeVM()
        vm.name = "   "
        vm.setKcal(300)
        XCTAssertFalse(
            vm.canSave,
            "CLAUDE.md §7.2.3: a whitespace-only name is empty after trimming"
        )
    }

    func test_commit_buildsFoodWithPer100gEqualToTypedValues_whenGramsIs100() async throws {
        let repo = MockFoodRepository()
        let vm = makeVM(repo: repo)
        vm.name = "Trail mix"
        vm.setKcal(300)
        vm.setProtein(12)
        vm.setFat(18)
        vm.setCarbs(24)

        _ = await vm.commit(uid: "uid-quickadd")

        let food = try XCTUnwrap(repo.materializeAndLogLastFood)
        XCTAssertEqual(
            food.per100g.kcal, 300, accuracy: 0.001,
            "CLAUDE.md §7.2.3 (June 2026): per100g = typed × (100/grams). " +
                "grams=100 → factor=1.0 → per100g.kcal = 300 × 1.0 = 300. " +
                "Catches a regression where the factor is applied when grams==defaultServingG."
        )
        XCTAssertEqual(
            food.per100g.p, 12, accuracy: 0.001,
            "CLAUDE.md §7.2.3: grams=100 → per100g.p = 12 × 1.0 = 12"
        )
        XCTAssertEqual(
            food.per100g.f, 18, accuracy: 0.001,
            "CLAUDE.md §7.2.3: grams=100 → per100g.f = 18 × 1.0 = 18"
        )
        XCTAssertEqual(
            food.per100g.c, 24, accuracy: 0.001,
            "CLAUDE.md §7.2.3: grams=100 → per100g.c = 24 × 1.0 = 24"
        )
        XCTAssertEqual(
            food.defaultServingG, 100,
            "CLAUDE.md §7.2.3: defaultServingG equals the entered weight (100 g at default)"
        )
        XCTAssertEqual(food.source, .userCreated, "CLAUDE.md §7.2.3: Quick Add food source is userCreated")
        XCTAssertEqual(food.name, "Trail mix", "Food name is the trimmed typed name")
        XCTAssertNil(food.barcode, "CLAUDE.md §6: a Quick Add food has no barcode")
    }

    func test_commit_buildsDiaryEntryWithGramsEqualTo100AndMatchingDay() async {
        let repo = MockFoodRepository()
        let vm = makeVM(meal: .breakfast, repo: repo)
        vm.name = "Trail mix"
        vm.setKcal(300)
        vm.setProtein(12)
        vm.setFat(18)
        vm.setCarbs(24)

        _ = await vm.commit(uid: "uid-quickadd")

        let entry = repo.materializeAndLogLastDiaryEntry
        XCTAssertEqual(
            entry?.grams, 100,
            "CLAUDE.md §7.2.3: diary grams = user-entered weight (100 at default); " +
                "grams/100 × per100g then recovers the typed totals"
        )
        XCTAssertEqual(entry?.day, defaultDay.iso, "CLAUDE.md §6/§7.2.3: day equals the CalendarDay injected at init")
        XCTAssertEqual(entry?.meal, .breakfast, "CLAUDE.md §7.2.3: entry meal is the meal the sheet was opened for")
        XCTAssertEqual(
            entry?.cachedMacros,
            CachedMacros(kcal: 300, p: 12, f: 18, c: 24),
            "CLAUDE.md §7.2.3: cachedMacros equals the typed absolute values (grams = 100)"
        )
        XCTAssertEqual(entry?.name, "Trail mix", "Diary entry carries the typed name")
    }

    func test_commit_stampsInjectedDay_notToday_perSchema6() async throws {
        let repo = MockFoodRepository()
        let pastDay = CalendarDay(year: 2026, month: 1, day: 2)
        let vm = makeVM(day: pastDay, repo: repo)
        vm.name = "Trail mix"
        vm.setKcal(300)

        _ = await vm.commit(uid: "uid-quickadd")

        let entry = try XCTUnwrap(repo.materializeAndLogLastDiaryEntry)
        XCTAssertEqual(
            entry.day,
            "2026-01-02",
            "CLAUDE.md §6 + §7.2.3: DiaryEntry.day must equal the CalendarDay injected at QuickAddViewModel.init. " +
                "CalendarDay(year:2026,month:1,day:2).iso == '2026-01-02'. " +
                "Guards the regression where food was written to today regardless of the viewed day."
        )
    }

    func test_commit_callsMaterializeAndLogExactlyOnce() async {
        let repo = MockFoodRepository()
        let vm = makeVM(repo: repo)
        vm.name = "Trail mix"
        vm.setKcal(300)

        let didCommit = await vm.commit(uid: "uid-quickadd")

        XCTAssertTrue(didCommit, "A valid commit returns true")
        XCTAssertEqual(
            repo.materializeAndLogCallCount,
            1,
            "CLAUDE.md §7.2.3 + caloriest-add-food-sheet §5: both CTAs funnel into a single materializeAndLog WriteBatch"
        )
        XCTAssertEqual(repo.materializeAndLogLastUid, "uid-quickadd", "The commit forwards the active uid")
        XCTAssertFalse(vm.saving, "saving flips back to false after a successful commit")
        XCTAssertNil(vm.saveError, "no error on a successful commit")
    }

    func test_commit_failure_setsSaveErrorAndReturnsFalse() async {
        let repo = MockFoodRepository()
        repo.materializeAndLogError = MockError()
        let vm = makeVM(repo: repo)
        vm.name = "Trail mix"
        vm.setKcal(300)

        let didCommit = await vm.commit(uid: "uid-quickadd")

        XCTAssertFalse(didCommit, "A failed commit returns false so the sheet stays open")
        XCTAssertNotNil(vm.saveError, "CLAUDE.md §7.2.3: a thrown WriteBatch surfaces saveError")
        XCTAssertFalse(vm.saving, "saving flips back to false after a failed commit")
        XCTAssertEqual(repo.materializeAndLogCallCount, 1, "the WriteBatch was attempted exactly once before throwing")
    }

    func test_commit_blockedWhenCannotSave_doesNotCallRepository() async {
        let repo = MockFoodRepository()
        let vm = makeVM(repo: repo)

        let didCommit = await vm.commit(uid: "uid-quickadd")

        XCTAssertFalse(didCommit, "commit is a no-op while canSave is false")
        XCTAssertEqual(repo.materializeAndLogCallCount, 0, "no write happens when the form is invalid")
    }

    func test_grams_defaultIs100_perSpec() {
        let vm = makeVM()
        XCTAssertEqual(
            vm.grams,
            QuickAddViewModel.defaultServingG,
            "CLAUDE.md §7.2.3: grams initialises to defaultServingG = 100. " +
                "Catches a regression where grams is initialised to 0 or a different sentinel."
        )
        XCTAssertEqual(
            vm.grams, 100,
            "Spec constant: QuickAddViewModel.defaultServingG == 100"
        )
    }

    func test_setGrams_belowMin_clampsTo1() {
        let vm = makeVM()
        vm.setGrams(0)
        XCTAssertEqual(
            vm.grams, QuickAddViewModel.minServingG,
            "CLAUDE.md §7.2.3: setGrams clamps to [minServingG, maxServingG]; " +
                "0 is below minServingG=1 → must clamp to 1. " +
                "Catches an off-by-one where setGrams(0) yields 0 (division-by-zero in per100g factor)."
        )
    }

    func test_setGrams_aboveMax_clampsTo2000() {
        let vm = makeVM()
        vm.setGrams(2001)
        XCTAssertEqual(
            vm.grams, QuickAddViewModel.maxServingG,
            "CLAUDE.md §7.2.3: setGrams(2001) exceeds maxServingG=2000 → must clamp to 2000. " +
                "Catches a missing upper-bound guard."
        )
    }

    func test_setGrams_atBoundaryMin_stays1() {
        let vm = makeVM()
        vm.setGrams(1)
        XCTAssertEqual(vm.grams, 1, "CLAUDE.md §7.2.3: setGrams(1) is exactly at minServingG — must not be clamped further")
    }

    func test_setGrams_atBoundaryMax_stays2000() {
        let vm = makeVM()
        vm.setGrams(2000)
        XCTAssertEqual(vm.grams, 2000, "CLAUDE.md §7.2.3: setGrams(2000) is exactly at maxServingG — must not be clamped further")
    }

    func test_commit_grams150_buildsFoodWith_per100gScaledByFactor() async throws {
        let repo = MockFoodRepository()
        let vm = makeVM(repo: repo)
        vm.name = "Porridge"
        vm.setKcal(300)
        vm.setProtein(12)
        vm.setFat(18)
        vm.setCarbs(24)
        vm.setGrams(150)

        _ = await vm.commit(uid: "uid-quickadd")

        let food = try XCTUnwrap(repo.materializeAndLogLastFood)
        XCTAssertEqual(
            food.per100g.kcal, 200, accuracy: 0.001,
            "CLAUDE.md §7.2.3: per100g.kcal = typed_kcal × (100 / grams) = 300 × (100/150) = 200.0. " +
                "Catches a regression where the factor is not applied (returns 300 instead of 200)."
        )
        XCTAssertEqual(
            food.per100g.p, 8, accuracy: 0.001,
            "CLAUDE.md §7.2.3: per100g.p = 12 × (100/150) = 8.0"
        )
        XCTAssertEqual(
            food.per100g.f, 12, accuracy: 0.001,
            "CLAUDE.md §7.2.3: per100g.f = 18 × (100/150) = 12.0"
        )
        XCTAssertEqual(
            food.per100g.c, 16, accuracy: 0.001,
            "CLAUDE.md §7.2.3: per100g.c = 24 × (100/150) = 16.0"
        )
        XCTAssertEqual(
            food.defaultServingG, 150,
            "CLAUDE.md §7.2.3: defaultServingG must equal the user-entered weight (150). " +
                "Catches a regression where defaultServingG is hardcoded to 100."
        )
    }

    func test_commit_grams150_buildsDiaryEntryWith_typedTotalsAsCachedMacros_and150grams() async {
        let repo = MockFoodRepository()
        let vm = makeVM(meal: .lunch, repo: repo)
        vm.name = "Porridge"
        vm.setKcal(300)
        vm.setProtein(12)
        vm.setFat(18)
        vm.setCarbs(24)
        vm.setGrams(150)

        _ = await vm.commit(uid: "uid-quickadd")

        let entry = repo.materializeAndLogLastDiaryEntry
        XCTAssertEqual(
            entry?.grams, 150,
            "CLAUDE.md §7.2.3: diary entry grams must equal the user-entered weight (150). " +
                "Catches a regression where grams is hardcoded to 100 in buildDiaryEntry."
        )
        XCTAssertEqual(
            entry?.cachedMacros,
            CachedMacros(kcal: 300, p: 12, f: 18, c: 24),
            "CLAUDE.md §7.2.3: cachedMacros stores the typed absolute totals, not per-100 g values. " +
                "Catches a regression where per100g values are written to cachedMacros."
        )
    }

    func test_commit_grams150_gramsDividedBy100_timesPerHundredG_recoversTypedTotals() async throws {
        let repo = MockFoodRepository()
        let vm = makeVM(repo: repo)
        vm.name = "Porridge"
        vm.setKcal(300)
        vm.setProtein(12)
        vm.setFat(18)
        vm.setCarbs(24)
        vm.setGrams(150)

        _ = await vm.commit(uid: "uid-quickadd")

        let food = try XCTUnwrap(repo.materializeAndLogLastFood)
        let entry = try XCTUnwrap(repo.materializeAndLogLastDiaryEntry)
        let factor = entry.grams / 100.0

        XCTAssertEqual(
            factor * food.per100g.kcal, 300, accuracy: 0.1,
            "CLAUDE.md §7.2.3 invariant: grams/100 × per100g.kcal must recover the typed kcal total (300). " +
                "Catches a mismatch between buildFood and buildDiaryEntry — e.g. grams stored as 100 but per100g scaled."
        )
        XCTAssertEqual(
            factor * food.per100g.p, 12, accuracy: 0.1,
            "CLAUDE.md §7.2.3 invariant: grams/100 × per100g.p must recover typed protein (12)"
        )
        XCTAssertEqual(
            factor * food.per100g.f, 18, accuracy: 0.1,
            "CLAUDE.md §7.2.3 invariant: grams/100 × per100g.f must recover typed fat (18)"
        )
        XCTAssertEqual(
            factor * food.per100g.c, 24, accuracy: 0.1,
            "CLAUDE.md §7.2.3 invariant: grams/100 × per100g.c must recover typed carbs (24)"
        )
    }

    func test_setKcal_negativeValue_clampsToZero() {
        let vm = makeVM()
        vm.setKcal(-50)
        XCTAssertEqual(vm.kcal, 0, "CLAUDE.md §7.2.3: numeric fields parse-clamp to >= 0")
    }

    func test_adjustKcal_belowZero_clampsToZero() {
        let vm = makeVM()
        vm.setKcal(5)
        vm.adjustKcal(by: -10)
        XCTAssertEqual(vm.kcal, 0, "Decrement step never drives kcal below 0 (prototype Math.max(0, k-10))")
    }

    func test_setProtein_decimalValue_storesExact() {
        let vm = makeVM()
        vm.setProtein(2.01)
        XCTAssertEqual(
            vm.proteinG, 2.01, accuracy: 0.0001,
            "CLAUDE.md §7.2.3 (Jun-2026 decimal input): setProtein(2.01) clamp = min(max(0, 2.01), 999.99) = 2.01. " +
                "Catches a regression where proteinG is quantized to Int before storage."
        )
    }

    func test_setFat_decimalValue_storesExact() {
        let vm = makeVM()
        vm.setFat(2.01)
        XCTAssertEqual(
            vm.fatG, 2.01, accuracy: 0.0001,
            "CLAUDE.md §7.2.3 (Jun-2026 decimal input): setFat(2.01) clamp = min(max(0, 2.01), 999.99) = 2.01. " +
                "Catches a field-swap bug or Int-cast regression on fatG."
        )
    }

    func test_setCarbs_decimalValue_storesExact() {
        let vm = makeVM()
        vm.setCarbs(2.01)
        XCTAssertEqual(
            vm.carbsG, 2.01, accuracy: 0.0001,
            "CLAUDE.md §7.2.3 (Jun-2026 decimal input): setCarbs(2.01) clamp = min(max(0, 2.01), 999.99) = 2.01. " +
                "Catches a regression where carbsG is silently cast to Int."
        )
    }

    func test_setProtein_negativeValue_clampsToZero() {
        let vm = makeVM()
        vm.setProtein(-5)
        XCTAssertEqual(
            vm.proteinG, 0, accuracy: 0.0001,
            "CLAUDE.md §7.2.3: setProtein(-5) clamp = min(max(0, -5), 999.99) = 0. " +
                "Catches a missing lower-bound guard on the Double macro setter."
        )
    }

    func test_setProtein_aboveMax_clampsTo999_99() {
        let vm = makeVM()
        vm.setProtein(1000)
        XCTAssertEqual(
            vm.proteinG, 999.99, accuracy: 0.0001,
            "CLAUDE.md §7.2.3 (Jun-2026 maxMacroGrams=Double 999.99): setProtein(1000) clamp = min(max(0, 1000), 999.99) = 999.99. " +
                "Catches a missing upper-bound guard on the Double macro setter."
        )
    }

    func test_setProtein_atCeiling999_99_isValid_notClamped() {
        let vm = makeVM()
        vm.setProtein(999.99)
        XCTAssertEqual(
            vm.proteinG, 999.99, accuracy: 0.0001,
            "CLAUDE.md §7.2.3 (Jun-2026 maxMacroGrams=Double 999.99): setProtein(999.99) = min(max(0, 999.99), 999.99) = 999.99. " +
                "999.99 is the exact ceiling — must be accepted unchanged, not rounded down. " +
                "Catches a regression where the old Int(999) ceiling silently truncates to 999.0."
        )
    }

    func test_macros_reflectsDecimalProtein_inCachedMacros() {
        let vm = makeVM()
        vm.name = "Test"
        vm.setKcal(100)
        vm.setProtein(2.01)
        let entry = vm.buildDiaryEntry()
        XCTAssertEqual(
            entry.cachedMacros.p, 2.01, accuracy: 0.0001,
            "CLAUDE.md §7.2.3 (Jun-2026 decimal input): cachedMacros.p must equal the Double proteinG = 2.01 exactly. " +
                "Catches a regression where macros are built from an Int cast of proteinG."
        )
    }

    func test_per100g_withDecimalProteinAndGrams50_doublesProteinValue() async throws {
        let repo = MockFoodRepository()
        let vm = makeVM(repo: repo)
        vm.name = "DecimalTest"
        vm.setKcal(100)
        vm.setProtein(2.01)
        vm.setGrams(50)

        _ = await vm.commit(uid: "uid-decimal")

        let food = try XCTUnwrap(repo.materializeAndLogLastFood)
        XCTAssertEqual(
            food.per100g.p, 4.02, accuracy: 0.001,
            "CLAUDE.md §7.2.3: per100g.p = proteinG × (100 / grams) = 2.01 × (100 / 50) = 2.01 × 2.0 = 4.02. " +
                "Catches a regression where the factor uses Int division (100/50 → 2) correctly BUT " +
                "where Double(proteinG) → Int cast would yield per100g.p = 4.0 instead of 4.02."
        )
    }

    func test_canSave_remainsUnaffectedByDecimalMacroValues() {
        let vm = makeVM()
        vm.setProtein(2.01)
        vm.setFat(1.5)
        vm.setCarbs(10.75)
        XCTAssertFalse(
            vm.canSave,
            "CLAUDE.md §7.2.3: canSave = kcal > 0 && name non-empty. " +
                "Non-zero decimal macro values must not enable Save when kcal == 0 and name is empty. " +
                "Catches a regression where any non-zero macro value incorrectly gates canSave."
        )
    }
}
