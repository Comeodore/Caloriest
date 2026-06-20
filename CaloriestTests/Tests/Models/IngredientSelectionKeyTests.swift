import XCTest
@testable import Caloriest

@MainActor
final class IngredientSelectionKeyTests: BaseTestCase {

    func test_selectionKey_withPresentId_prefixedWithId() {
        let ingredient = Ingredient.makeMock(id: "ing-chicken", name: "Chicken Thigh Raw")
        XCTAssertEqual(
            ingredient.selectionKey,
            "id:ing-chicken",
            "Ingredient.selectionKey contract (Bug B fix): a non-nil non-empty id produces 'id:<id>' — " +
                "catches removing the prefix or falling through to the identity branch."
        )
    }

    func test_selectionKey_withNilId_prefixedWithIdentity() {
        let ingredient = Ingredient.makeMock(id: nil, name: "Espresso", brand: nil)
        XCTAssertEqual(
            ingredient.selectionKey,
            "identity:espresso|",
            "Ingredient.selectionKey contract (Bug B fix): a nil id produces 'identity:<normalizedNameBrandKey>' — " +
                "catches returning just the key without the prefix, or returning nil/empty."
        )
    }

    func test_selectionKey_nilId_twoIngredientsWithDifferentNames_yieldDistinctKeys() {
        let espresso = Ingredient.makeMock(id: nil, name: "Espresso", brand: nil)
        let cappuccino = Ingredient.makeMock(id: nil, name: "Cappuccino", brand: nil)
        XCTAssertNotEqual(
            espresso.selectionKey,
            cappuccino.selectionKey,
            "Bug B regression: 'every visible recent row must have a unique stable identity' — " +
                "two nil-id ingredients with different names must NOT share a key. " +
                "The original bug keyed on Optional<String>.none, collapsing all nil-id rows to the last item."
        )
    }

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

    func test_selectionKey_nilId_sameNameSameBrand_yieldSameKey_idempotent() {
        let first = Ingredient.makeMock(id: nil, name: "Yellow Onion", brand: "MockFarm")
        let second = Ingredient.makeMock(id: nil, name: "Yellow Onion", brand: "MockFarm")
        XCTAssertEqual(
            first.selectionKey,
            second.selectionKey,
            "Ingredient.selectionKey contract: the same conceptual ingredient (same name+brand, no id) must " +
                "produce the same key — catches adding per-instance random entropy."
        )
    }

    func test_selectionKey_whitespaceOnlyId_treatedAsAbsent_usesIdentityPrefix() {
        let ingredient = Ingredient.makeMock(id: "   ", name: "Vanilla Sugar", brand: nil)
        XCTAssertTrue(
            ingredient.selectionKey.hasPrefix("identity:"),
            "Ingredient.selectionKey contract: a whitespace-only id is treated as absent via trimmedNonEmpty — " +
                "catches using a blank string as a Firestore doc id, which would produce 'id:   '."
        )
    }
}
