import Foundation
@testable import Caloriest

final nonisolated class MockDishRepository: DishRepositoryProtocol {

    var saveDishHandler: ((Dish, [Ingredient], String) async throws -> String)?
    private(set) var saveDishCallCount = 0
    private(set) var saveDishLastDish: Dish?
    private(set) var saveDishLastHistory: [Ingredient]?
    private(set) var saveDishLastUid: String?
    private(set) var saveDishHistoryCreatedIngredients: [Ingredient] = []
    private(set) var saveDishHistoryUpdatedCount = 0
    private(set) var saveDishHistorySkippedIngredientNames: [String] = []

    var deleteDishHandler: ((String, String) async throws -> Void)?
    private(set) var deleteDishCallCount = 0
    private(set) var deleteDishLastArgs: (id: String, uid: String)?

    var importDishesHandler: (([Dish], [Dish], String) async throws -> Int)?
    private(set) var importDishesCallCount = 0
    private(set) var importDishesLastDishes: [Dish]?
    private(set) var importDishesLastExisting: [Dish]?
    private(set) var importDishesLastUid: String?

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
        saveDishHistoryCreatedIngredients = []
        saveDishHistoryUpdatedCount = 0
        saveDishHistorySkippedIngredientNames = []
        for ingredient in dish.ingredients {
            let match = history.first { ingredient.identity.matches($0.identity) }
            if let match, match.id != nil {
                saveDishHistoryUpdatedCount += 1
                continue
            }
            guard let source = ingredient.source else {
                saveDishHistorySkippedIngredientNames.append(ingredient.name)
                continue
            }
            saveDishHistoryCreatedIngredients.append(
                Ingredient(
                    id: nil,
                    name: ingredient.name,
                    brand: ingredient.brand,
                    barcode: nil,
                    per100g: ingredient.per100g,
                    isLiquid: ingredient.isLiquid,
                    emoji: ingredient.emoji,
                    imageURL: ingredient.imageURL,
                    source: source,
                    lastUsedAt: nil,
                    createdAt: nil,
                    updatedAt: nil
                )
            )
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

    func importDishes(_ dishes: [Dish], existing: [Dish], uid: String) async throws -> Int {
        importDishesCallCount += 1
        importDishesLastDishes = dishes
        importDishesLastExisting = existing
        importDishesLastUid = uid
        if let handler = importDishesHandler {
            return try await handler(dishes, existing, uid)
        }
        var takenNames = Set(existing.map { Self.normalizedName($0.name) })
        var writtenCount = 0
        for dish in dishes {
            let key = Self.normalizedName(dish.name)
            guard !takenNames.contains(key) else { continue }
            takenNames.insert(key)
            writtenCount += 1
        }
        return writtenCount
    }

    private static func normalizedName(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
