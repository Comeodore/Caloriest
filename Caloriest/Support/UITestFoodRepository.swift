import CaloriestShared
import Foundation
import OSLog

final nonisolated class UITestFoodRepository: FoodRepositoryProtocol {

    private static let logger: Logger = .caloriest(.repositoryFood)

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

    func applyIdentityEdit(
        foodIdPath: String,
        name: String,
        brand: String?,
        uid: String
    ) async throws {
        Self.logger
            .info("[Food] UITestFoodRepository.applyIdentityEdit foodId=\(foodIdPath, privacy: .private)")
        await MainActor.run {
            UITestDiaryStore.shared.applyFoodEdit(foodIdPath: foodIdPath, name: name, brand: brand)
        }
    }

    func commitCart(items: [CartCommitItem], uid: String) async throws {
        Self.logger.info("[Food] UITestFoodRepository.commitCart items=\(items.count, privacy: .public)")
        for item in items {
            let entryId = "uitest-entry-\(UUID().uuidString)"
            var foodId: String?
            var dishId: String?
            switch item.kind {
            case let .ownLibraryFood(id): foodId = "foods/\(id)"
            case .remoteFood, .customFood: foodId = "foods/uitest-food-\(UUID().uuidString)"
            case let .dish(id): dishId = "dishes/\(id)"
            }
            let entry = DiaryEntry(
                id: entryId,
                day: item.day,
                meal: item.meal,
                foodId: foodId,
                dishId: dishId,
                grams: item.grams,
                cachedMacros: item.cachedMacros,
                name: item.name,
                brand: item.brand,
                isLiquid: item.isLiquid,
                emoji: item.emoji,
                createdAt: nil,
                updatedAt: nil
            )
            await MainActor.run {
                UITestDiaryStore.shared.append(entry)
            }
        }
    }
}
