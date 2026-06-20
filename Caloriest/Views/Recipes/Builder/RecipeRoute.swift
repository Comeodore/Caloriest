import Foundation

enum RecipeRoute: Hashable {
    case nameStep(RecipeDraftViewModel)
    case ingredientsStep(RecipeDraftViewModel)
    case reviewStep(RecipeDraftViewModel)
    case ingredientSelect(RecipeDraftViewModel)
    case ingredientSearch(RecipeDraftViewModel, seed: String)
    case scan(RecipeDraftViewModel)
}
