import Foundation

enum CartItem: Identifiable, Hashable {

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
            case let .remote(slug, _):
                "food.remote.\(slug)"
            case let .custom(localId):
                "food.custom.\(localId)"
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

    var isFixedRecipe: Bool {
        switch self {
        case .food: false
        case let .recipe(dish, _): RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG)
        }
    }

    var defaultGrams: Int {
        switch self {
        case let .food(food):
            return Int((food.lastLoggedGrams ?? food.defaultServingG ?? 100).rounded())
        case let .recipe(dish, lastUsedGrams):
            if RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG) {
                return Int(dish.rawWeightG.rounded())
            }
            return Int((lastUsedGrams ?? dish.cookedWeightG ?? 100).rounded())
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

    var per100g: CachedMacros {
        switch self {
        case let .food(food): food.per100g
        case let .recipe(dish, _): dish.per100g
        }
    }
}
