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
    case repositoryProfile = "Repository.Profile"
    case repositoryDiary = "Repository.Diary"
    case repositoryFood = "Repository.Food"
    case repositoryUsername = "Repository.Username"
    case networkingFood = "Networking.Food"
}

nonisolated extension Logger {
    static func caloriest(_ category: LogCategory) -> Logger {
        Logger(subsystem: "com.caloriest.app", category: category.rawValue)
    }
}
