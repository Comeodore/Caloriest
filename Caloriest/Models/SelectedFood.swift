import Foundation

nonisolated struct SelectedFood: Hashable {

    enum Provenance: Hashable {
        case ownLibrary(foodId: String)
        case remote(slug: String, barcode: String?)
    }

    var name: String
    var brand: String?
    var per100g: CachedMacros
    var defaultServingG: Double?
    var lastLoggedGrams: Double?
    var imageURL: String?
    var isLiquid: Bool
    var source: FoodSource
    var provenance: Provenance
    var packageG: Double?
}

nonisolated extension SelectedFood {

    init(
        remote product: FoodProduct,
        source: FoodSource,
        per100g: CachedMacros,
        name: String,
        brand: String?,
        defaultServingG: Double?,
        isLiquid: Bool,
        slug: String,
        barcode: String?
    ) {
        self.init(
            name: name,
            brand: brand,
            per100g: per100g,
            defaultServingG: defaultServingG,
            lastLoggedGrams: nil,
            imageURL: product.imageURL,
            isLiquid: isLiquid,
            source: source,
            provenance: .remote(slug: slug, barcode: barcode),
            packageG: product.packageG
        )
    }

    init(ownLibrary food: Food, foodId: String, defaultServingG: Double?, lastLoggedGrams: Double? = nil) {
        self.init(
            name: food.name,
            brand: food.brand,
            per100g: food.per100g,
            defaultServingG: defaultServingG,
            lastLoggedGrams: lastLoggedGrams,
            imageURL: food.imageURL,
            isLiquid: food.isLiquid ?? false,
            source: food.source,
            provenance: .ownLibrary(foodId: foodId),
            packageG: food.packageG
        )
    }
}
