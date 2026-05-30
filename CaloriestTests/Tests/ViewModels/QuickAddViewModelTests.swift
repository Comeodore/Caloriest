import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class QuickAddViewModelTests: BaseTestCase {

    private struct MockError: Error {}

    private let fixedNow = Date(timeIntervalSince1970: 1_748_563_200)

    private func makeVM(
        meal: Meal = .breakfast,
        repo: MockFoodRepository = MockFoodRepository()
    ) -> QuickAddViewModel {
        QuickAddViewModel(meal: meal, foodRepository: repo) { self.fixedNow }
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

    func test_commit_buildsFoodWithPer100gEqualToTypedValues() async {
        let repo = MockFoodRepository()
        let vm = makeVM(repo: repo)
        vm.name = "Trail mix"
        vm.setKcal(300)
        vm.setProtein(12)
        vm.setFat(18)
        vm.setCarbs(24)

        _ = await vm.commit(uid: "uid-quickadd")

        let food = repo.materializeAndLogLastFood
        XCTAssertEqual(food?.per100g.kcal, 300, "CLAUDE.md §7.2.3: per100g kcal is the literal typed kcal")
        XCTAssertEqual(food?.per100g.p, 12, "CLAUDE.md §7.2.3: per100g protein is the literal typed grams")
        XCTAssertEqual(food?.per100g.f, 18, "CLAUDE.md §7.2.3: per100g fat is the literal typed grams")
        XCTAssertEqual(food?.per100g.c, 24, "CLAUDE.md §7.2.3: per100g carbs is the literal typed grams")
        XCTAssertEqual(food?.defaultServingG, 100, "CLAUDE.md §7.2.3: defaultServingG = 100 keeps per-100g invariant")
        XCTAssertEqual(food?.source, .userCreated, "CLAUDE.md §7.2.3: Quick Add food source is userCreated")
        XCTAssertEqual(food?.name, "Trail mix", "Food name is the trimmed typed name")
        XCTAssertNil(food?.barcode, "CLAUDE.md §6: a Quick Add food has no barcode")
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
        let expectedDay = CalendarDay(date: fixedNow, timeZone: .current).iso
        XCTAssertEqual(entry?.grams, 100, "CLAUDE.md §7.2.3: diary grams = 100 so grams/100 × per100g yields the typed totals")
        XCTAssertEqual(entry?.day, expectedDay, "CLAUDE.md §6/§7.2.3: day is today's ISO from AppCalendar + TimeZone.current")
        XCTAssertEqual(entry?.meal, .breakfast, "CLAUDE.md §7.2.3: entry meal is the meal the sheet was opened for")
        XCTAssertEqual(
            entry?.cachedMacros,
            CachedMacros(kcal: 300, p: 12, f: 18, c: 24),
            "CLAUDE.md §7.2.3: cachedMacros equals the typed absolute values (grams = 100)"
        )
        XCTAssertEqual(entry?.name, "Trail mix", "Diary entry carries the typed name")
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
}
