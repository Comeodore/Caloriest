import Foundation

nonisolated struct Dish: Identifiable, Equatable {

    var id: String?
    var name: String
    var descriptionText: String?
    var imageURL: String?
    var ingredients: [DishIngredient]
    var rawWeightG: Double
    var cookedWeightG: Double?
    var totals: CachedMacros
    var per100g: CachedMacros
    var isLiquid: Bool?
    var isReceived = false
    var authorName: String?
}

extension Dish {

    var summaryLine: String {
        if RecipeMath.isFixed(cookedWeightG: cookedWeightG) {
            return String(localized: "Whole recipe · \(Quantity.kcal(totals.kcal))")
        }
        return Quantity.kcalPer100(per100g.kcal, isLiquid: isLiquid)
    }
}

nonisolated struct DishIngredient: Codable, Hashable {

    var ingredientId: String?
    var name: String
    var brand: String?
    var grams: Double
    var per100g: CachedMacros
    var isLiquid: Bool?
    var imageURL: String?
    var source: FoodSource?
}

nonisolated extension DishIngredient {

    var identity: IngredientIdentity {
        IngredientIdentity(barcode: nil, name: name, brand: brand)
    }
}
