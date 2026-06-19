@preconcurrency import FirebaseAuth
import Foundation

enum RepositoryFactory {

    static var isUITestBypassActive: Bool {
        UITestEnvironment.isRunningUITests && UITestEnvironment.shouldBypassFirebase
    }

    static func foodRepository() -> FoodRepositoryProtocol {
        isUITestBypassActive ? UITestFoodRepository() : FoodRepository()
    }

    static func diaryRepository() -> DiaryRepositoryProtocol {
        isUITestBypassActive ? UITestDiaryRepository() : DiaryRepository()
    }

    static func dishRepository() -> DishRepositoryProtocol {
        isUITestBypassActive ? UITestDishRepository() : DishRepository()
    }

    static func ingredientRepository() -> IngredientRepositoryProtocol {
        isUITestBypassActive ? UITestIngredientRepository() : IngredientRepository()
    }

    static func sharedRecipeRepository() -> SharedRecipeRepositoryProtocol {
        isUITestBypassActive ? UITestSharedRecipeRepository() : SharedRecipeRepository()
    }

    static func foodSearchClient() -> FoodSearchClientProtocol {
        if isUITestBypassActive, UITestEnvironment.shouldMockFoodSearchResults {
            return UITestFoodSearchClient()
        }
        return FoodSearchClient { try await Auth.auth().currentUser?.getIDToken() }
    }

    static var shouldUseUITestDiaryStore: Bool {
        isUITestBypassActive
    }
}
