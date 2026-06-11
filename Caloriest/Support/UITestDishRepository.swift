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
}
