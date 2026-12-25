import XCTest
@testable import Caloriest

@MainActor
final class RecipeIngredientsProblemTests: BaseTestCase {

    private func makeDraft(_ ingredients: [Ingredient], grams: [String] = []) -> RecipeDraftViewModel {
        let draft = RecipeDraftViewModel(
            dishRepository: MockDishRepository(),
            imageRepository: MockRecipeImageRepository()
        )
        draft.appendIngredients(ingredients)
        for (row, text) in zip(draft.rows, grams) {
            draft.setGrams(rowId: row.rowId, text: text)
        }
        return draft
    }

    func test_noIngredients() {
        XCTAssertEqual(makeDraft([]).ingredientsProblem?.message, "Add at least one ingredient")
    }

    func test_missingGrams_pointToTheFirstRowWithoutThem() {
        let draft = makeDraft(
            [.makeMock(name: "Water"), .makeMock(name: "Rice"), .makeMock(name: "Salt")],
            grams: ["200"]
        )
        XCTAssertEqual(draft.ingredientsProblem?.message, "Enter the grams")
        XCTAssertEqual(draft.ingredientsProblem?.rowId, draft.rows[1].rowId)
    }

    func test_missingAmountOfALiquid_asksForMl() {
        let draft = makeDraft([.makeMock(name: "Milk", isLiquid: true)])
        XCTAssertEqual(draft.ingredientsProblem?.message, "Enter the ml")
    }

    func test_zeroGrams_countAsMissing() {
        let draft = makeDraft([.makeMock(name: "Rice")], grams: ["0"])
        XCTAssertEqual(draft.ingredientsProblem?.message, "Enter the grams")
    }

    func test_tooMuch_saysWhatIsAllowed() {
        let draft = makeDraft([.makeMock(name: "Rice")], grams: ["5001"])
        XCTAssertEqual(
            draft.ingredientsProblem,
            .amountOutOfRange(rowId: draft.rows[0].rowId, isLiquid: false)
        )
    }

    func test_tooManyIngredients() {
        let many = (0..<41).map { Ingredient.makeMock(id: "\($0)", name: "Ingredient \($0)") }
        let draft = makeDraft(many, grams: Array(repeating: "10", count: 41))
        XCTAssertEqual(draft.ingredientsProblem, .tooMany)
        XCTAssertEqual(draft.ingredientsProblem?.message, "Up to 40 ingredients")
    }

    func test_next_afterAFilledRow_goesToTheFollowingEmptyOne() {
        let draft = makeDraft(
            [.makeMock(name: "Water"), .makeMock(name: "Rice"), .makeMock(name: "Salt"), .makeMock(name: "Oil")],
            grams: ["", "80", "", "10"]
        )
        XCTAssertEqual(draft.nextRowToFill(after: draft.rows[1].rowId), draft.rows[2].rowId)
        XCTAssertEqual(draft.nextRowToFill(after: draft.rows[3].rowId), draft.rows[0].rowId)
    }

    func test_next_withNothingEntered_staysAndExplains() {
        let draft = makeDraft([.makeMock(name: "Water"), .makeMock(name: "Rice")], grams: ["", ""])
        XCTAssertNil(draft.nextRowToFill(after: draft.rows[0].rowId))
        XCTAssertNil(draft.nextRowToFill(after: nil))
        XCTAssertEqual(draft.ingredientsProblem?.message, "Enter the grams")
        XCTAssertEqual(draft.ingredientsProblem?.rowId, draft.rows[0].rowId)
    }

    func test_next_whenEveryRowIsFilled_hasNoRowLeft() {
        let draft = makeDraft([.makeMock(name: "Water"), .makeMock(name: "Rice")], grams: ["200", "80"])
        XCTAssertNil(draft.nextRowToFill(after: draft.rows[0].rowId))
    }

    func test_filledRows_haveNoProblem() {
        XCTAssertNil(makeDraft([.makeMock(name: "Rice")], grams: ["80"]).ingredientsProblem)
    }

    func test_zeroGrams_areNeverSaved() async {
        let repository = MockDishRepository()
        let draft = RecipeDraftViewModel(
            dish: .makeMock(ingredients: [.makeMock(name: "Rice", grams: 80)]),
            dishRepository: repository,
            imageRepository: MockRecipeImageRepository()
        )
        draft.setGrams(rowId: draft.rows[0].rowId, text: "0")

        let saved = await draft.save(uid: "user-1", history: [])

        XCTAssertFalse(saved)
        XCTAssertEqual(repository.saveDishCallCount, 0)
    }

    func test_addedIngredients_askForTheAmountOfTheFirstOne_once() {
        let draft = makeDraft([.makeMock(name: "Water")])
        _ = draft.takeAttention()
        draft.appendIngredients([.makeMock(name: "Rice"), .makeMock(name: "Salt")])

        XCTAssertEqual(draft.takeAttention()?.rowId, draft.rows[1].rowId)
        XCTAssertNil(draft.takeAttention())
    }

    func test_existingIngredient_pointsToItsRowAndSaysSo() {
        let draft = makeDraft([.makeMock(name: "Water"), .makeMock(name: "Rice")])
        draft.pointToExistingRow(draft.rows[1])

        XCTAssertEqual(
            draft.takeAttention(),
            .init(rowId: draft.rows[1].rowId, alreadyAddedName: "Rice")
        )
        XCTAssertEqual(draft.highlightedRowId, draft.rows[1].rowId)
        XCTAssertEqual(draft.rows.count, 2)
    }
}
