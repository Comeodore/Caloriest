import XCTest
@testable import Caloriest

@MainActor
final class SharedRecipesTests: BaseTestCase {

    private let potato = "00000000-0000-4000-8000-000000000001"
    private let oil = "00000000-0000-4000-8000-000000000002"
    private let sauce = "00000000-0000-4000-8000-000000000003"

    private func foodJSON(_ id: String, _ name: String, source: String = "zakaz", kcal: String, macros: (String, String, String)) -> String {
        """
        {"id":"\(id)","inLibrary":false,"name":"\(name)","brand":null,"source":"\(source)","catalogSlug":null,"hasImage":false,
         "barcode":null,"isLiquid":false,"kcalPer100":\(kcal),"proteinPer100":\(macros.0),"fatPer100":\(macros.1),
         "carbsPer100":\(macros.2),"servingG":null,"packageG":null,"lastUsedInRecipeAt":null,"createdAt":"2026-12-26T10:00:00.000Z"}
        """
    }

    private func rowJSON(_ state: String, _ name: String, number: Int, cooked: String, foods: [(id: String, grams: Int, json: String)]) -> String {
        let ingredients = foods.enumerated().map { index, food in
            #"{"id":"00000000-0000-4000-8000-000000000\#(number)\#(index)","foodId":"\#(food.id)","grams":\#(food.grams)}"#
        }
        return """
        {"state":"\(state)","recipe":{"id":"00000000-0000-4000-8000-0000000001\(number)","inLibrary":true,"name":"\(name)",
         "description":null,"photoId":"photo-1","isLiquid":false,"cookedWeightG":\(cooked),"isReceived":true,
         "authorName":"Anna","createdAt":"2026-12-26T10:00:00.000Z","ingredients":[\(ingredients.joined(separator: ","))]},
         "foods":[\(foods.map(\.json).joined(separator: ","))]}
        """
    }

    private func decode(_ rows: String...) throws -> SharedRecipes {
        let json = #"{"recipes":[\#(rows.joined(separator: ","))]}"#
        return try JSONDecoder().decode(SharedRecipes.self, from: Data(json.utf8))
    }

    func test_invitation_becomesOffers_withTotalsComputedHere() throws {
        let potatoes = (potato, 800, foodJSON(potato, "Potato", source: "varus", kcal: "77", macros: ("2", "0.1", "17")))
        let shared = try decode(
            rowJSON("new", "Pancakes", number: 10, cooked: "700", foods: [
                potatoes, (oil, 40, foodJSON(oil, "Oil", kcal: "884", macros: ("0", "100", "0")))
            ]),
            rowJSON("added", "Mash", number: 11, cooked: "null", foods: [potatoes]),
            rowJSON("yours", "Fries", number: 12, cooked: "null", foods: [potatoes])
        )

        XCTAssertEqual(shared.authorName, "Anna")
        XCTAssertEqual(shared.offers.map(\.standing), [.new, .added, .yours])
        XCTAssertEqual(shared.offers.map(\.dish.name), ["Pancakes", "Mash", "Fries"])
        XCTAssertEqual(shared.newCount, 1)
        let dish = shared.offers[0].dish
        XCTAssertEqual(dish.imageURL, "https://caloriest-api.comeodore.services/v1/recipe-image/photo-1")
        XCTAssertEqual(dish.ingredients.map(\.name), ["Potato", "Oil"])
        XCTAssertEqual(dish.ingredients.map(\.grams), [800, 40])
        XCTAssertEqual(dish.ingredients.first?.source, .zakaz, "a shop this app does not know")
        XCTAssertEqual(dish.totals.kcal, 969.6, accuracy: 0.001, "8 × 77 + 0.4 × 884")
        XCTAssertEqual(dish.totals.p, 16, accuracy: 0.001)
        XCTAssertEqual(dish.totals.f, 40.8, accuracy: 0.001)
        XCTAssertEqual(dish.totals.c, 136, accuracy: 0.001)
        XCTAssertEqual(dish.per100g.kcal, 138.514, accuracy: 0.001, "969.6 kcal over 700 g cooked")
    }

    func test_ingredientWithUnknownMacros_keepsTheCalories_andGivesUnknownMacros() throws {
        let shared = try decode(rowJSON("new", "Potatoes with sauce", number: 10, cooked: "null", foods: [
            (potato, 800, foodJSON(potato, "Potato", kcal: "77", macros: ("2", "0.1", "17"))),
            (sauce, 100, foodJSON(sauce, "Sauce", kcal: "80", macros: ("null", "null", "null")))
        ]))

        let dish = try XCTUnwrap(shared.offers.first?.dish)
        XCTAssertEqual(dish.totals.kcal, 696, accuracy: 0.001, "616 + 80")
        XCTAssertTrue(dish.totals.areMacrosUnknown)
        XCTAssertTrue(dish.per100g.areMacrosUnknown)
    }
}
