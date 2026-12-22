import Foundation

nonisolated struct ScannedProduct {

    let name: String
    let imageURL: String?
    let emoji: String?
    let per100g: CachedMacros
    let isEstimate: Bool
    let details: String?
    let per100Text: String
    let servingText: String?

    init(_ food: SelectedFood) {
        name = food.name
        imageURL = food.imageURL
        emoji = food.emoji
        per100g = food.per100g
        isEstimate = food.source == .gemini
        details = ProductFacts.joined(food.brand, ProductFacts.pack(food.packageG, isLiquid: food.isLiquid))
        per100Text = ProductFacts.per100(food.per100g.kcal, isLiquid: food.isLiquid)
        servingText = ProductFacts.serving(
            food.defaultServingG,
            kcalPer100: food.per100g.kcal,
            isLiquid: food.isLiquid
        )
    }

    init(_ ingredient: Ingredient) {
        name = ingredient.name
        imageURL = ingredient.imageURL
        emoji = ingredient.emoji
        per100g = ingredient.per100g
        isEstimate = ingredient.source == .gemini
        details = ingredient.brand?.trimmedNonEmpty
        per100Text = ProductFacts.per100(ingredient.per100g.kcal, isLiquid: ingredient.isLiquid ?? false)
        servingText = nil
    }
}
