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

    var summaryLine: String {
        if RecipeMath.isFixed(cookedWeightG: cookedWeightG) {
            return "\(KcalFormat.plain(totals.kcal)) kcal · whole portion"
        }
        let unit = MacroFormat.unitShort(isLiquid: isLiquid ?? false)
        return "\(KcalFormat.plain(per100g.kcal)) kcal / 100 \(unit)"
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
