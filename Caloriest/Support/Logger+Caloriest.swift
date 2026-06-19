import OSLog

nonisolated enum LogCategory: String {
    case appLifecycle = "App.Lifecycle"
    case auth = "Auth"
    case onboarding = "Onboarding"
    case diary = "Diary"
    case diaryDelete = "Diary.Delete"
    case diarySwipe = "Diary.Swipe"
    case scan = "Scan"
    case profile = "Profile"
    case addFood = "AddFood"
    case recipe = "Recipe"
    case ingredients = "Ingredients"
    case repositoryProfile = "Repository.Profile"
    case repositoryDiary = "Repository.Diary"
    case repositoryFood = "Repository.Food"
    case repositoryDish = "Repository.Dish"
    case repositoryIngredient = "Repository.Ingredient"
    case repositoryUsername = "Repository.Username"
    case repositorySharedRecipe = "Repository.SharedRecipe"
    case networkingFood = "Networking.Food"
    case networkingShare = "Networking.Share"
    case networkingProxy = "Networking.Proxy"
    case sharing = "Sharing"
}

nonisolated extension Logger {
    static func caloriest(_ category: LogCategory) -> Logger {
        Logger(subsystem: "com.caloriest.app", category: category.rawValue)
    }
}
