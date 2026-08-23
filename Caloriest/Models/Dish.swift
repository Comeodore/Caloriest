@preconcurrency import FirebaseFirestore
import Foundation

struct Dish: Codable, Identifiable, Equatable {

    @DocumentID var id: String?
    var name: String
    var descriptionText: String?
    var emoji: String?
    var imageURL: String?
    var ingredients: [DishIngredient]
    var rawWeightG: Double
    var cookedWeightG: Double?
    var totals: CachedMacros
    var per100g: CachedMacros
    var isLiquid: Bool?
    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?
}

nonisolated struct DishIngredient: Codable, Hashable {

    var ingredientId: String?
    var name: String
    var brand: String?
    var grams: Double
    var per100g: CachedMacros
    var isLiquid: Bool?
    var emoji: String?
    var imageURL: String?
    var source: FoodSource?
}

nonisolated extension DishIngredient {

    var identity: IngredientIdentity {
        IngredientIdentity(barcode: nil, name: name, brand: brand)
    }
}
