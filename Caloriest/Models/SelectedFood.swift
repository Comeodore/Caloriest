import Foundation

nonisolated struct SelectedFood: Hashable {

    enum Provenance: Hashable {
        case ownLibrary(foodId: String)
        case remote(slug: String, barcode: String?)
        case custom(localId: String)
    }

    var name: String
    var brand: String?
    var per100g: CachedMacros
    var defaultServingG: Double?
    var servingName: String?
    var emoji: String?
    var imageURL: String?
    var isLiquid: Bool
    var source: FoodSource
    var provenance: Provenance
}
