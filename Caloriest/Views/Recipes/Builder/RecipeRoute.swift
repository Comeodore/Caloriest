import Foundation

enum RecipeRoute: Hashable {
    case detail(dishId: String)
    case nameStep(RecipeDraftViewModel)
    case ingredientsStep(RecipeDraftViewModel)
    case reviewStep(RecipeDraftViewModel)
    case ingredientSelect(RecipeDraftViewModel)
    case ingredientSearch(RecipeDraftViewModel, seed: String)
    case scan(RecipeDraftViewModel)
    case createProduct(RecipeDraftViewModel, ProductPrefill)

    var isScan: Bool {
        if case .scan = self { return true }
        return false
    }

    var isIngredientSearch: Bool {
        if case .ingredientSearch = self { return true }
        return false
    }

    var isCreateProduct: Bool {
        if case .createProduct = self { return true }
        return false
    }

    var isAboveIngredientSelection: Bool {
        isScan || isIngredientSearch || isCreateProduct
    }

    var isAboveIngredients: Bool {
        if case .ingredientSelect = self { return true }
        return isAboveIngredientSelection
    }

    var startedDraft: RecipeDraftViewModel? {
        if case let .nameStep(draft) = self { return draft }
        return nil
    }
}
