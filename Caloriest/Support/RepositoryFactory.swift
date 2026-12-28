import Foundation

nonisolated enum RepositoryFactory {
    static func foodRepository() -> FoodRepositoryProtocol {
        FoodRepository()
    }

    static func diaryRepository() -> DiaryRepositoryProtocol {
        DiaryRepository()
    }

    static func weightRepository() -> WeightRepositoryProtocol {
        WeightRepository()
    }

    static func measurementsRepository() -> MeasurementsRepositoryProtocol {
        MeasurementsRepository()
    }

    static func dishRepository() -> DishRepositoryProtocol {
        DishRepository()
    }

    static func ingredientRepository() -> IngredientRepositoryProtocol {
        IngredientRepository()
    }

    static func sharedRecipeRepository() -> SharedRecipeRepositoryProtocol {
        SharedRecipeRepository()
    }

    static func recipeImageRepository() -> RecipeImageRepositoryProtocol {
        RecipeImageRepository()
    }

    static func foodSearchClient() -> FoodSearchClientProtocol {
        FoodSearchClient(tokenProvider: SessionToken.current)
    }
}
