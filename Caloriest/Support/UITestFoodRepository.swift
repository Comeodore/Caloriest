import CaloriestShared
import Foundation
import OSLog

final nonisolated class UITestFoodRepository: FoodRepositoryProtocol {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Repository.Food")

    func findByBarcode(_ barcode: String, uid: String) async throws -> Food? {
        nil
    }

    @discardableResult
    func materializeAndLog(
        food: Food,
        diaryEntry: DiaryEntry,
        uid: String
    ) async throws -> (foodId: String, entryId: String) {
        let foodId = "uitest-food-\(UUID().uuidString)"
        let entryId = "uitest-entry-\(UUID().uuidString)"
        var entry = diaryEntry
        entry.id = entryId
        entry.foodId = "foods/\(foodId)"
        Self.logger
            .info(
                "[Food] UITestFoodRepository.materializeAndLog day=\(entry.day, privacy: .public) meal=\(entry.meal.rawValue, privacy: .public)"
            )
        await MainActor.run {
            UITestDiaryStore.shared.append(entry)
        }
        return (foodId: foodId, entryId: entryId)
    }
}
