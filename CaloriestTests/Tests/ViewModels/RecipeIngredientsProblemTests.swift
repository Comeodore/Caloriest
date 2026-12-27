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
}
