@preconcurrency import FirebaseFirestore
import Foundation

nonisolated struct RecipeDraftSnapshot: Codable, Equatable {

    struct Original: Codable, Equatable {

        let id: String
        let name: String
        let descriptionText: String?
        let emoji: String?
        let imageURL: String?
        let ingredients: [DishIngredient]
        let rawWeightG: Double
        let cookedWeightG: Double?
        let totals: CachedMacros
        let per100g: CachedMacros
        let isLiquid: Bool?
        let createdAt: Date?

        init?(_ dish: Dish) {
            guard let id = dish.id else { return nil }
            self.id = id
            name = dish.name
            descriptionText = dish.descriptionText
            emoji = dish.emoji
            imageURL = dish.imageURL
            ingredients = dish.ingredients
            rawWeightG = dish.rawWeightG
            cookedWeightG = dish.cookedWeightG
            totals = dish.totals
            per100g = dish.per100g
            isLiquid = dish.isLiquid
            createdAt = dish.createdAt?.dateValue()
        }

        var dish: Dish {
            Dish(
                id: id,
                name: name,
                descriptionText: descriptionText,
                emoji: emoji,
                imageURL: imageURL,
                ingredients: ingredients,
                rawWeightG: rawWeightG,
                cookedWeightG: cookedWeightG,
                totals: totals,
                per100g: per100g,
                isLiquid: isLiquid,
                createdAt: createdAt.map(Timestamp.init(date:)),
                updatedAt: nil
            )
        }
    }

    let original: Original?
    let name: String
    let descriptionText: String
    let isLiquid: Bool
    let rows: [RecipeDraftViewModel.Row]
    let cookedWeightText: String
    let rawWeightWhenWeighed: Double?
    let photoURL: String?
    let previousImageURL: String?
    let uploadedImageIds: [String]
}
