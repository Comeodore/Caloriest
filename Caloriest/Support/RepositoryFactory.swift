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

    static func foodSearchClient() -> FoodSearchClientProtocol {
        if isUITestBypassActive, UITestEnvironment.shouldMockFoodSearchResults {
            return UITestFoodSearchClient()
        }
        return FoodSearchClient()
    }

    static var shouldUseUITestDiaryStore: Bool {
        isUITestBypassActive
    }
}
