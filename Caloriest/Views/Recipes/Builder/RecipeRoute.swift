import Foundation

enum RecipeRoute: Hashable {
    case detail(dishId: String)
    case nameStep(RecipeDraftViewModel)
    case ingredientsStep(RecipeDraftViewModel)
    case reviewStep(RecipeDraftViewModel)
    case ingredientSelect(RecipeDraftViewModel)
    case ingredientSearch(RecipeDraftViewModel, seed: String)
    case scan(RecipeDraftViewModel)

    var isDetail: Bool {
        if case .detail = self { return true }
        return false
    }

    var isScan: Bool {
        if case .scan = self { return true }
        return false
    }

    var isIngredientSearch: Bool {
        if case .ingredientSearch = self { return true }
        return false
    }
}
