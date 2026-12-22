import Foundation

nonisolated struct ProductEdit: Equatable {

    var name: String
    var brand: String?
    var isLiquid: Bool
    var per100g: CachedMacros
    var defaultServingG: Double?

    func isCarried(by food: Food) -> Bool {
        food.name == name
            && food.brand == brand
            && food.per100g == per100g
            && (food.isLiquid ?? false) == isLiquid
    }
}
