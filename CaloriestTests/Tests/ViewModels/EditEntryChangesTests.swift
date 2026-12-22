import XCTest
@testable import Caloriest

@MainActor
final class EditEntryChangesTests: BaseTestCase {

    private let diary = MockDiaryRepository()

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    private func makeVM(grams: Double = 150, brand: String? = nil, isLiquid: Bool? = nil, foodId: String? = "foods/f") -> EditEntryViewModel {
        EditEntryViewModel(
            entry: .makeMock(
                id: "e1", meal: .lunch, foodId: foodId, grams: grams, name: "Granola", brand: brand, isLiquid: isLiquid
            ),
            diaryRepository: diary,
            foodRepository: MockFoodRepository()
        )
    }

    func test_openAndClose_hasNothingToLose() {
        XCTAssertFalse(makeVM().hasUnsavedWork)
        XCTAssertFalse(makeVM(grams: 0.4, brand: "Axa").hasUnsavedWork)
    }

    func test_everyChange_countsAsUnsavedWork_untilItIsTakenBack() {
        let changes: [(String, (EditEntryViewModel) -> Void, (EditEntryViewModel) -> Void)] = [
            ("amount", { $0.setGrams(160) }, { $0.setGrams(150) }),
            ("meal", { $0.meal = .dinner }, { $0.meal = .lunch }),
            ("name", { $0.name = "Muesli" }, { $0.name = "Granola" }),
            ("brand", { $0.brand = "Axa" }, { $0.brand = "" })
        ]
        for (field, change, takeBack) in changes {
            let vm = makeVM()
            change(vm)
            XCTAssertTrue(vm.hasUnsavedWork, field)
            takeBack(vm)
            XCTAssertFalse(vm.hasUnsavedWork, field)
        }
    }

    func test_greyedSave_saysWhatIsMissing() {
        let vm = makeVM()
        XCTAssertNil(vm.problem)
        vm.setGramsFromText(0)
        XCTAssertEqual(vm.problem, "Enter an amount")
        vm.setGramsFromText(0.5)
        XCTAssertEqual(vm.problem, "The smallest amount is 1 g")
        vm.setGrams(20)
        vm.name = "  "
        XCTAssertEqual(vm.problem, "Enter a name")
    }

    func test_drink_saysMillilitres() {
        let vm = makeVM(isLiquid: true)
        vm.setGramsFromText(0.5)
        XCTAssertEqual(vm.problem, "The smallest amount is 1 ml")
    }

    func test_save_movesTheEntryToTheChosenMeal() async {
        let vm = makeVM()
        vm.meal = .dinner
        let saved = await vm.commit(uid: "u")
        XCTAssertTrue(saved)
        XCTAssertEqual(diary.updateEntryLastMeal, .dinner)
        XCTAssertEqual(diary.updateEntryLastGrams, 150)
    }

    func test_save_keepsTheMealWhenItWasNotChanged() async {
        _ = await makeVM().commit(uid: "u")
        XCTAssertEqual(diary.updateEntryLastMeal, .lunch)
    }

    private func correctedProduct(updatedPastEntries: Bool) -> SavedProduct {
        SavedProduct(
            foodId: "f",
            food: .makeMock(id: "f", name: "Muesli", brand: "Axa", per100g: CachedMacros(kcal: 400, p: 8, f: 6, c: 70), isLiquid: false),
            updatedPastEntries: updatedPastEntries
        )
    }

    func test_correctedProduct_showsNewValues_whenPastEntriesWereUpdated() async {
        let vm = makeVM()
        vm.adopt(correctedProduct(updatedPastEntries: true))
        XCTAssertEqual(vm.name, "Muesli")
        XCTAssertEqual(vm.computedMacros.kcal, 600)
        XCTAssertFalse(vm.hasUnsavedWork)
        _ = await vm.commit(uid: "u")
        XCTAssertEqual(diary.updateEntryLastMacros?.kcal, 600, "Save must not bring the old values back")
    }

    func test_correctedProduct_leavesThisEntry_whenPastEntriesWereKept() {
        let vm = makeVM()
        let before = vm.computedMacros
        vm.adopt(correctedProduct(updatedPastEntries: false))
        XCTAssertEqual(vm.computedMacros, before)
        XCTAssertEqual(vm.name, "Muesli")
    }

    func test_correctedProduct_keepsWhatIsBeingTyped() {
        let vm = makeVM()
        vm.name = "My granola"
        vm.setGrams(90)
        vm.adopt(correctedProduct(updatedPastEntries: true))
        XCTAssertEqual(vm.name, "My granola")
        XCTAssertEqual(vm.grams, 90)
        XCTAssertEqual(vm.computedMacros.kcal, 360)
        XCTAssertTrue(vm.hasUnsavedWork)
    }
}
