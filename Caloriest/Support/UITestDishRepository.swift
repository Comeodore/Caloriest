import Foundation
import OSLog

final nonisolated class UITestDishRepository: DishRepositoryProtocol {

    private static let logger: Logger = .caloriest(.repositoryDish)

    @discardableResult
    func saveDishUpsertingIngredients(
        dish: Dish,
        history: [Ingredient],
        uid: String
    ) async throws -> String {
        Self.logger
            .info(
                "[Dish] UITestDishRepository.save name=\(dish.name, privacy: .private) ingredients=\(dish.ingredients.count, privacy: .public)"
            )
        return await MainActor.run {
            UITestIngredientStore.shared.upsert(from: dish.ingredients)
            return UITestDishStore.shared.upsert(dish)
        }
    }

    func deleteDish(id: String, uid: String) async throws {
        Self.logger.info("[Dish] UITestDishRepository.delete dishId=\(id, privacy: .private)")
        await MainActor.run {
            UITestDishStore.shared.delete(dishId: id)
        }
    }

    func importDishes(_ dishes: [Dish], existing: [Dish], uid: String) async throws -> Int {
        Self.logger
            .info(
                "[Dish] UITestDishRepository.import incoming=\(dishes.count, privacy: .public) existing=\(existing.count, privacy: .public)"
            )
        return await MainActor.run {
            var takenNames = Set(existing.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
            var written = 0
            for dish in dishes {
                let key = dish.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !takenNames.contains(key) else { continue }
                takenNames.insert(key)
                var copy = dish
                copy.id = nil
                copy.createdAt = nil
                copy.updatedAt = nil
                UITestDishStore.shared.upsert(copy)
                written += 1
            }
            return written
        }
    }
}
