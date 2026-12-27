import Foundation

nonisolated struct Ingredient: Identifiable, Equatable {

    var id: String?
    var name: String
    var brand: String?
    var barcode: String?
    var per100g: CachedMacros
    var isLiquid: Bool?
    var imageURL: String?
    var source: FoodSource
}

nonisolated extension Ingredient {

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

nonisolated extension Ingredient {

    init(food: Food) {
        self.init(
            id: nil,
            name: food.name,
            brand: food.brand,
            barcode: food.barcode,
            per100g: food.per100g,
            isLiquid: food.isLiquid,
            imageURL: food.imageURL,
            source: food.source
        )
    }

    init(from selected: SelectedFood) {
        let barcode: String? = switch selected.provenance {
        case let .remote(_, code): code
        case .ownLibrary: nil
        }
        self.init(
            id: nil,
            name: selected.name,
            brand: selected.brand,
            barcode: barcode,
            per100g: selected.per100g,
            isLiquid: selected.isLiquid,
            imageURL: selected.imageURL,
            source: selected.source
        )
    }

    init(
        remote product: FoodProduct,
        source: FoodSource,
        per100g: CachedMacros,
        fallbackName: String,
        fallbackIsLiquid: Bool?
    ) {
        self.init(
            id: nil,
            name: product.name ?? fallbackName,
            brand: product.brand,
            barcode: product.barcode,
            per100g: per100g,
            isLiquid: product.isLiquid ?? fallbackIsLiquid ?? false,
            imageURL: product.imageURL,
            source: source
        )
    }
}
