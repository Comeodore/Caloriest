import OSLog

nonisolated enum LogCategory: String {
    case appLifecycle = "App.Lifecycle"
    case auth = "Auth"
    case onboarding = "Onboarding"
    case diary = "Diary"
    case diaryDelete = "Diary.Delete"
    case scan = "Scan"
    case profile = "Profile"
    case addFood = "AddFood"
    case recipe = "Recipe"
    case ingredients = "Ingredients"
    case weight = "Weight"
    case repositoryReads = "Repository.Reads"
    case repositoryWrites = "Repository.Writes"
    case repositoryProfile = "Repository.Profile"
    case repositoryDiary = "Repository.Diary"
    case repositoryWeight = "Repository.Weight"
    case repositoryFood = "Repository.Food"
    case repositoryDish = "Repository.Dish"
    case repositoryIngredient = "Repository.Ingredient"
    case repositorySharedRecipe = "Repository.SharedRecipe"
    case repositoryRecipeImage = "Repository.RecipeImage"
    case networkingFood = "Networking.Food"
    case networkingProxy = "Networking.Proxy"
    case sharing = "Sharing"
}

nonisolated extension Logger {
    static func caloriest(_ category: LogCategory) -> Logger {
        Logger(subsystem: "com.caloriest.app", category: category.rawValue)
    }
}
