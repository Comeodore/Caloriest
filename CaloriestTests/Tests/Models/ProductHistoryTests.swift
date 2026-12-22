import XCTest
@testable import Caloriest

final class ProductHistoryTests: BaseTestCase {

    private func remote(slug: String, barcode: String?) -> CartItem {
        var food = SelectedFood.makeMockOwnLibrary(foodId: "x", defaultServingG: 350)
        food.provenance = .remote(slug: slug, barcode: barcode)
        return .food(food)
    }

    private let history = ProductHistory(
        foods: [
            .makeMock(id: "milk", barcode: "04820000000017", slug: "silpo-milk"),
            .makeMock(id: "oats", barcode: nil, slug: "zakaz-oats")
        ],
        entries: [
            .makeMock(id: "1", foodId: "foods/milk", grams: 180),
            .makeMock(id: "2", foodId: "foods/milk", grams: 250),
            .makeMock(id: "3", foodId: "foods/oats", grams: 45)
        ]
    )

    func test_foundOnline_offersTheAmountEatenLastTime() {
        XCTAssertEqual(history.remembering(remote(slug: "other", barcode: "04820000000017")).defaultGrams, 180)
        XCTAssertEqual(history.remembering(remote(slug: "zakaz-oats", barcode: nil)).defaultGrams, 45)
    }

    func test_foundOnlineAgain_keepsWhatTheUserCorrected() {
        var corrected = Food.makeMock(id: "milk", barcode: "04820000000017", per100g: CachedMacros(kcal: 52, p: 3, f: 2.5, c: 4.7))
        corrected.name = "Our milk"
        let history = ProductHistory(foods: [corrected], entries: [])
        let item = history.remembering(remote(slug: "other", barcode: "04820000000017"))
        XCTAssertEqual(item.id, "food.lib.milk")
        XCTAssertEqual(item.displayName, "Our milk")
        XCTAssertEqual(item.per100g.kcal, 52)
    }

    func test_unknownProduct_staysAsItIs() {
        XCTAssertEqual(history.remembering(remote(slug: "new", barcode: nil)).defaultGrams, 350)
    }
}
