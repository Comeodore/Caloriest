import Foundation
@testable import Caloriest

final nonisolated class MockDishRepository: DishRepositoryProtocol {

    var saveDishHandler: ((Dish, [Ingredient], String) async throws -> String)?
    private(set) var saveDishCallCount = 0
    private(set) var saveDishLastDish: Dish?
    private(set) var saveDishLastHistory: [Ingredient]?
    private(set) var saveDishLastUid: String?

    var deleteDishHandler: ((String, String) async throws -> Void)?
    private(set) var deleteDishCallCount = 0
    private(set) var deleteDishLastArgs: (id: String, uid: String)?

    @discardableResult
    func saveDishUpsertingIngredients(
        dish: Dish,
        history: [Ingredient],
        uid: String
    ) async throws -> String {
        saveDishCallCount += 1
        saveDishLastDish = dish
        saveDishLastHistory = history
        saveDishLastUid = uid
        if let handler = saveDishHandler {
            return try await handler(dish, history, uid)
        }
        return "mock-dish-id"
    }

    func deleteDish(id: String, uid: String) async throws {
        deleteDishCallCount += 1
        deleteDishLastArgs = (id, uid)
        if let handler = deleteDishHandler {
            try await handler(id, uid)
        }
    }
}
