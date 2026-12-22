import XCTest
@testable import Caloriest

final class OfferedAmountTests: FirestoreTestCase {

    private func food(serving: Double?, last: Double? = nil, pack: Double? = nil, source: FoodSource = .silpo) -> CartItem {
        var food = SelectedFood.makeMockOwnLibrary(foodId: "f", defaultServingG: serving, lastLoggedGrams: last)
        food.packageG = pack
        food.source = source
        return .food(food)
    }

    func test_lastEatenAmount_comesFirst() {
        XCTAssertEqual(food(serving: 40, last: 65, pack: 350).defaultGrams, 65)
    }

    func test_neverEaten_offersTheServing() {
        XCTAssertEqual(food(serving: 40, pack: 350).defaultGrams, 40)
    }

    func test_nothingKnown_offers100() {
        XCTAssertEqual(food(serving: nil, pack: 350).defaultGrams, 100)
        XCTAssertEqual(food(serving: 0).defaultGrams, 100)
    }

    func test_shopServingThatIsTheWholePack_isNotOffered() {
        XCTAssertEqual(food(serving: 350, pack: 350).defaultGrams, 100)
        XCTAssertEqual(food(serving: 350, pack: 350).packageGrams, 350)
    }

    func test_ownServing_isOfferedAlsoWhenItIsTheWholePack() {
        XCTAssertEqual(food(serving: 150, pack: 150, source: .userCreated).defaultGrams, 150)
    }

    func test_packSize_isKeptWithTheStoredProduct_andMayBeMissing() throws {
        var food = Food.makeMock()
        XCTAssertNil(try firestoreRoundTrip(food, documentPath: "users/uid/foods/f").packageG)
        food.packageG = 350
        XCTAssertEqual(try firestoreRoundTrip(food, documentPath: "users/uid/foods/f").packageG, 350)
    }
}
