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

extension Dish {

    nonisolated struct Content: Hashable {
        let name: String
        let descriptionText: String?
        let isLiquid: Bool
        let cookedWeightG: Double?
        let ingredients: [DishIngredient]
    }

    var content: Content {
        Content(
            name: IngredientIdentity.normalized(name),
            descriptionText: descriptionText?.trimmedNonEmpty,
            isLiquid: isLiquid ?? false,
            cookedWeightG: cookedWeightG,
            ingredients: ingredients.map { ingredient in
                DishIngredient(
                    ingredientId: nil,
                    name: IngredientIdentity.normalized(ingredient.name),
                    brand: ingredient.brand?.trimmedNonEmpty.map(IngredientIdentity.normalized),
                    grams: ingredient.grams,
                    per100g: ingredient.per100g,
                    isLiquid: ingredient.isLiquid ?? false,
                    emoji: nil,
                    imageURL: nil,
                    source: nil
                )
            }
        )
    }
}

extension Dish {

    var summaryLine: String {
        if RecipeMath.isFixed(cookedWeightG: cookedWeightG) {
            return String(localized: "Whole recipe · \(KcalFormat.plain(totals.kcal)) kcal")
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
    var emoji: String?
    var imageURL: String?
    var source: FoodSource?
}

nonisolated extension DishIngredient {

    var identity: IngredientIdentity {
        IngredientIdentity(barcode: nil, name: name, brand: brand)
    }
}
