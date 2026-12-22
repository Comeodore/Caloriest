import XCTest
@testable import Caloriest

@MainActor
final class IngredientPicksTests: BaseTestCase {

    func test_add_putsTheNewestPickFirst_andAsksTheListToShowEverything() {
        var picks = IngredientPicks()
        picks.add(.makeMock(id: nil, name: "Rice"))
        picks.add(.makeMock(id: nil, name: "Milk"))

        XCTAssertEqual(picks.found.map(\.name), ["Milk", "Rice"])
        XCTAssertEqual(picks.filterResetToken, 2)
    }

    func test_add_sameIngredientTwice_keepsOne() {
        var picks = IngredientPicks()
        picks.add(.makeMock(id: nil, name: "Rice", brand: "Jasmine"))
        picks.add(.makeMock(id: nil, name: "  rice ", brand: "JASMINE"))

        XCTAssertEqual(picks.found.count, 1)
    }

    func test_adopt_givesThePickItsStoredId() {
        var picks = IngredientPicks()
        let rice = Ingredient.makeMock(id: nil, name: "Rice")
        picks.add(rice)
        picks.adopt(.makeMock(id: "stored", name: "Rice"), replacing: rice.identity)

        XCTAssertEqual(picks.found.map(\.id), ["stored"])
    }
}
