import Foundation

nonisolated enum CartItem: Identifiable, Hashable {

    case food(SelectedFood)
    case recipe(Dish, lastUsedGrams: Double?)

    static func recipe(_ dish: Dish) -> CartItem {
        .recipe(dish, lastUsedGrams: nil)
    }

    nonisolated static func replacing(_ items: [CartItem], id: String, with replacement: CartItem) -> [CartItem] {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return items }
        var updated = items
        updated[index] = replacement
        return updated
    }

    static func == (lhs: CartItem, rhs: CartItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    var id: String {
        switch self {
        case let .food(food):
            switch food.provenance {
            case let .ownLibrary(foodId):
                "food.lib.\(foodId)"
            case let .remote(slug, _) where !slug.isEmpty:
                "food.remote.\(slug)"
            case let .remote(_, barcode?):
                "food.barcode.\(barcode)"
            case .remote:
                "food.named.\([food.brand, food.name].compactMap(\.self).joined(separator: "."))"
            }
        case let .recipe(dish, _):
            "dish.\(dish.id ?? dish.name)"
        }
    }

    var displayName: String {
        switch self {
        case let .food(food): food.name
        case let .recipe(dish, _): dish.name
        }
    }

    var brand: String? {
        switch self {
        case let .food(food): food.brand
        case .recipe: nil
        }
    }

    var emoji: String? {
        switch self {
        case let .food(food): food.emoji
        case let .recipe(dish, _): dish.emoji
        }
    }

    var imageURL: String? {
        switch self {
        case let .food(food): food.imageURL
        case let .recipe(dish, _): dish.imageURL
        }
    }

    var isLiquid: Bool {
        switch self {
        case let .food(food): food.isLiquid
        case let .recipe(dish, _): dish.isLiquid ?? false
        }
    }

    var isEstimate: Bool {
        guard case let .food(food) = self else { return false }
        return food.source == .gemini
    }

    var isFixedRecipe: Bool {
        switch self {
        case .food: false
        case let .recipe(dish, _): RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG)
        }
    }

    var defaultGrams: Double {
        switch self {
        case let .food(food):
            return food.lastLoggedGrams ?? (servingIsWholePack ? nil : portionGrams) ?? 100
        case let .recipe(dish, lastUsedGrams):
            if RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG) {
                return dish.rawWeightG
            }
            return lastUsedGrams ?? dish.cookedWeightG ?? 100
        }
    }

    var portionGrams: Double? {
        switch self {
        case let .food(food):
            guard let serving = food.defaultServingG, serving > 0 else { return nil }
            return serving
        case .recipe:
            return nil
        }
    }

    private var servingIsWholePack: Bool {
        guard case let .food(food) = self, food.source != .userCreated, let packageGrams else { return false }
        return PortionClamp.sameGrams(portionGrams, packageGrams)
    }

    var packageGrams: Double? {
        guard case let .food(food) = self, let packageG = food.packageG, packageG > 0 else { return nil }
        return packageG
    }

    var per100g: CachedMacros {
        switch self {
        case let .food(food): food.per100g
        case let .recipe(dish, _): dish.per100g
        }
    }
}
