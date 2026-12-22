import XCTest
@testable import Caloriest

@MainActor
final class HeavyEntryTests: BaseTestCase {

    private let diary = MockDiaryRepository()

    private func editor(grams: Double, kcal: Double, foodId: String? = nil) -> EditEntryViewModel {
        var entry = DiaryEntry.makeMock(
            foodId: foodId,
            grams: grams,
            cachedMacros: CachedMacros(kcal: kcal, p: 30, f: 20, c: 90)
        )
        entry.id = "entry"
        return EditEntryViewModel(
            entry: entry,
            diaryRepository: diary,
            foodRepository: MockFoodRepository()
        )
    }

    func test_renamingHeavyEntry_keepsAmountAndCalories() async {
        let vm = editor(grams: 1500, kcal: 2700)
        XCTAssertEqual(vm.grams, 1500)
        XCTAssertEqual(vm.computedMacros.kcal, 2700, accuracy: 0.001)

        vm.name = "Borscht, whole pot"
        let saved = await vm.commit(uid: "uid")

        XCTAssertTrue(saved)
        XCTAssertEqual(diary.updateEntryLastGrams, 1500)
        XCTAssertEqual(diary.updateEntryLastMacros, CachedMacros(kcal: 2700, p: 30, f: 20, c: 90))
    }

    func test_renamingPinchOfSomething_keepsAmountAndCalories() async {
        let vm = editor(grams: 0.4, kcal: 1.3)
        vm.name = "Saffron"
        let saved = await vm.commit(uid: "uid")

        XCTAssertTrue(saved)
        XCTAssertEqual(diary.updateEntryLastGrams, 0.4)
        XCTAssertEqual(diary.updateEntryLastMacros?.kcal, 1.3)
    }

    func test_typingHeavyAmount_isTakenAsTyped() {
        let vm = editor(grams: 100, kcal: 180)
        vm.setGramsFromText(1500)
        XCTAssertEqual(vm.grams, 1500)
        XCTAssertFalse(vm.showsSoftCapToast)
        XCTAssertEqual(vm.computedMacros.kcal, 2700, accuracy: 0.001)
    }

    func test_addingHeavyAmount_isTakenAsTyped() {
        let item = CartItem.food(SelectedFood.makeMockOwnLibrary(foodId: "soup"))
        let vm = CartCommitViewModel(
            items: [item],
            meal: .lunch,
            day: CalendarDay(year: 2026, month: 12, day: 22),
            foodRepository: MockFoodRepository()
        )
        vm.setGramsText(item, raw: "1500")
        XCTAssertEqual(vm.currentGrams(for: item), 1500)
        XCTAssertTrue(vm.isValid(item))
        XCTAssertFalse(vm.showsSoftCapToast)
    }

    func test_amountLimit_coversTheHeaviestCookedRecipe() {
        XCTAssertGreaterThanOrEqual(PortionClamp.portion.cap, RecipeMath.cookedWeightRange.upperBound)
    }

    func test_tooLargeAmount_isAnnounced() {
        let vm = editor(grams: 100, kcal: 180)
        vm.setGramsFromText(150_000)
        XCTAssertEqual(vm.grams, 99_999)
        XCTAssertTrue(vm.showsSoftCapToast)
    }
}
