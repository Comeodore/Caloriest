import XCTest
@testable import Caloriest

@MainActor
final class IngredientSelectionKeyTests: BaseTestCase {

    func test_selectionKey_nilId_sameNameDifferentBrand_yieldDistinctKeys() {
        let generic = Ingredient.makeMock(id: nil, name: "Cream 20%", brand: nil)
        let branded = Ingredient.makeMock(id: nil, name: "Cream 20%", brand: "MockDairy")
        XCTAssertNotEqual(
            generic.selectionKey,
            branded.selectionKey,
            "Ingredient.selectionKey contract: name+brand is a composite key in the nil-id path — " +
                "catches brand being ignored, which would collapse generic and branded variants."
        )
    }
}
