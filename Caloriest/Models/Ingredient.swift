@preconcurrency import FirebaseFirestore
import Foundation

struct Ingredient: Codable, Identifiable, Equatable {

    @DocumentID var id: String?
    var name: String
    var brand: String?
    var barcode: String?
    var per100g: CachedMacros
    var isLiquid: Bool?
    var emoji: String?
    var imageURL: String?
    var source: FoodSource
    @ServerTimestamp var lastUsedAt: Timestamp?
    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?
}

extension Ingredient {

    var identity: IngredientIdentity {
        IngredientIdentity(barcode: barcode, name: name, brand: brand)
    }

    var selectionKey: String {
        if let id = id?.trimmedNonEmpty {
            return "id:\(id)"
        }
        return "identity:\(identity.normalizedNameBrandKey)"
    }
}
