import Foundation

enum RepositoryFactory {

    static var isUITestBypassActive: Bool {
        UITestEnvironment.isRunningUITests && UITestEnvironment.shouldBypassFirebase
    }

    static func foodRepository() -> FoodRepositoryProtocol {
        isUITestBypassActive ? UITestFoodRepository() : FoodRepository()
    }

    static var shouldUseUITestDiaryStore: Bool {
        isUITestBypassActive
    }

    static var offSearchOverride: OFFSearchResponse? {
        guard UITestEnvironment.isRunningUITests, UITestEnvironment.shouldMockOffSearchResults else {
            return nil
        }
        return UITestEnvironment.offSearchFixture
    }
}
