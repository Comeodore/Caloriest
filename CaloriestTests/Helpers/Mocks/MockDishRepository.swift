import Foundation
@testable import Caloriest

final nonisolated class MockDishRepository: DishRepositoryProtocol {

    var saveDishHandler: ((Dish, [Ingredient], String) async throws -> String)?
    private(set) var saveDishCallCount = 0
    private(set) var saveDishLastDish: Dish?
    private(set) var saveDishLastUid: String?

    var deleteDishHandler: ((String, String) async throws -> Void)?
    private(set) var deleteDishCallCount = 0
    private(set) var deleteDishLastArgs: (id: String, uid: String)?

    var importDishesHandler: (([Dish], String) async throws -> Int)?
    private(set) var importDishesCallCount = 0
    private(set) var importDishesLastUid: String?

    @discardableResult
    func saveDishUpsertingIngredients(
        dish: Dish,
        history: [Ingredient],
        uid: String
    ) async throws -> String {
        saveDishCallCount += 1
        saveDishLastDish = dish
        saveDishLastUid = uid
        if let handler = saveDishHandler {
            return try await handler(dish, history, uid)
        }
        return "mock-dish-id"
    }

    var acknowledgesDeletes = true

    func deleteDish(id: String, uid: String, acknowledged: @escaping @Sendable () -> Void) async throws {
        deleteDishCallCount += 1
        deleteDishLastArgs = (id, uid)
        if let handler = deleteDishHandler {
            try await handler(id, uid)
        }
        if acknowledgesDeletes {
            acknowledged()
        }
    }

    func importDishes(_ dishes: [Dish], uid: String) async throws -> Int {
        importDishesCallCount += 1
        importDishesLastUid = uid
        return try await importDishesHandler?(dishes, uid) ?? dishes.count
    }

    var deletedIds: Set<String> = []

    func isDeleted(dishId: String, uid: String) async -> Bool {
        deletedIds.contains(dishId)
    }

    var photoIdsInUse: Set<String> = []
    private(set) var photosAskedAbout: [String] = []

    func isPhotoInUse(id: String, uid: String) async -> Bool {
        photosAskedAbout.append(id)
        return photoIdsInUse.contains(id)
    }
}
