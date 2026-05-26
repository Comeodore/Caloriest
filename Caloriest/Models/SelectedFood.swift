import Foundation

nonisolated struct SelectedFood: Hashable {

    enum Provenance: Hashable {
        case ownLibrary(foodId: String)
        case openFoodFacts(barcode: String, payload: OFFProduct)
    }

    var name: String
    var brand: String?
    var per100g: CachedMacros
    var defaultServingG: Double?
    var provenance: Provenance
}
