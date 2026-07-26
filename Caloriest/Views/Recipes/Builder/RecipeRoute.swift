import Foundation

enum RecipeRoute: Hashable {
    case nameStep(RecipeDraftViewModel)
    case ingredientsStep(RecipeDraftViewModel)
    case reviewStep(RecipeDraftViewModel)
    case ingredientSelect(RecipeDraftViewModel)
    case ingredientSearch(RecipeDraftViewModel, seed: String)
    case scan(RecipeDraftViewModel)

    var isScan: Bool {
        if case .scan = self { return true }
        return false
    }

    var isIngredientSearch: Bool {
        if case .ingredientSearch = self { return true }
        return false
    }
}
