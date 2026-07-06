import Foundation

enum CartItem: Identifiable, Hashable {

    case food(SelectedFood)
    case recipe(Dish, lastUsedGrams: Double?)

    static func recipe(_ dish: Dish) -> CartItem {
        .recipe(dish, lastUsedGrams: nil)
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
            case let .remote(slug, _, _):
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
        case .recipe: nil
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
            return Int((food.defaultServingG ?? 100).rounded())
        case let .recipe(dish, lastUsedGrams):
            if RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG) {
                return Int(dish.rawWeightG.rounded())
            }
            return Int((lastUsedGrams ?? dish.cookedWeightG ?? 100).rounded())
        }
    }

    var per100g: CachedMacros {
        switch self {
        case let .food(food): food.per100g
        case let .recipe(dish, _): dish.per100g
        }
    }

    var summaryKcal: Double {
        switch self {
        case let .food(food):
            let serving = food.defaultServingG ?? 100
            return food.per100g.kcal * serving / 100.0
        case let .recipe(dish, _):
            return isFixedRecipe ? dish.totals.kcal : dish.per100g.kcal
        }
    }
}
