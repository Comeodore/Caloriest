import XCTest
@testable import Caloriest

@MainActor
final class CookedWeightTests: BaseTestCase {

    private func draft(rawGrams: String) throws -> RecipeDraftViewModel {
        let vm = RecipeDraftViewModel(
            dishRepository: MockDishRepository(),
            imageRepository: MockRecipeImageRepository()
        )
        vm.name = "Soup"
        vm.appendIngredients([Ingredient.makeMock()])
        try vm.setGrams(rowId: XCTUnwrap(vm.rows.first).rowId, text: rawGrams)
        return vm
    }

    private func type(_ text: String, into vm: RecipeDraftViewModel) {
        for length in 1...text.count {
            vm.setCookedText(String(text.prefix(length)))
        }
    }

    func test_typedInFull_isWhatIsSaved_notItsFirstDigits() throws {
        let vm = try draft(rawGrams: "500")
        type("2000", into: vm)
        vm.finishCookedWeight()

        XCTAssertEqual(vm.cookedWeightText, "2000")
        XCTAssertEqual(vm.buildDish().cookedWeightG, 2000)
        XCTAssertEqual(vm.cookedProblem, .doubtful)
        XCTAssertTrue(vm.needsCookedConfirmation)
    }

    func test_plausibleWeight_needsNoQuestion() throws {
        let vm = try draft(rawGrams: "1000")
        type("800", into: vm)
        vm.finishCookedWeight()

        XCTAssertEqual(vm.buildDish().cookedWeightG, 800)
        XCTAssertNil(vm.cookedProblem)
        XCTAssertFalse(vm.needsCookedConfirmation)
    }

    func test_ingredientsChangeSoThatItNoLongerFits_isQuestioned() throws {
        let vm = try draft(rawGrams: "1000")
        type("800", into: vm)
        vm.finishCookedWeight()

        try vm.setGrams(rowId: XCTUnwrap(vm.rows.first).rowId, text: "200")

        XCTAssertEqual(vm.cookedProblem, .doubtful)
        XCTAssertTrue(vm.needsCookedConfirmation)
    }

    func test_ingredientsChangeAfterWeighing_isNoted() throws {
        let vm = try draft(rawGrams: "1000")
        type("800", into: vm)
        vm.finishCookedWeight()
        XCTAssertFalse(vm.cookedWeightIsStale)

        try vm.setGrams(rowId: XCTUnwrap(vm.rows.first).rowId, text: "1500")

        XCTAssertTrue(vm.cookedWeightIsStale)
        XCTAssertFalse(vm.needsCookedConfirmation)
    }

    func test_impossibleWeight_cannotBeSaved_andIsNotReplaced() throws {
        let vm = try draft(rawGrams: "1000")
        type("150000", into: vm)
        vm.finishCookedWeight()

        XCTAssertEqual(vm.cookedWeightText, "150000")
        XCTAssertEqual(vm.cookedProblem, .outOfRange)
        XCTAssertFalse(vm.canSave)
    }

    func test_reopenedRecipeWithUnusualWeight_isNotQuestionedAgain() {
        let dish = Dish.makeMock(rawWeightG: 100, cookedWeightG: 1000)
        let vm = RecipeDraftViewModel(
            dish: dish,
            dishRepository: MockDishRepository(),
            imageRepository: MockRecipeImageRepository()
        )
        XCTAssertEqual(vm.cookedProblem, .doubtful)
        XCTAssertFalse(vm.needsCookedConfirmation)
        XCTAssertFalse(vm.cookedWeightIsStale)
    }
}
