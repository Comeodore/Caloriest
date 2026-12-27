import Foundation

nonisolated struct ProductEdit: Equatable {

    var name: String
    var brand: String?
    var isLiquid: Bool
    var per100g: CachedMacros
    var defaultServingG: Double?
}
