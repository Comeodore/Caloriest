import Foundation
@testable import Caloriest

final nonisolated class MockSharedRecipeRepository: SharedRecipeRepositoryProtocol {

    var publishHandler: (([Dish], String) async throws -> URL)?
    private(set) var publishCallCount = 0
    private(set) var publishLastDishes: [Dish]?
    private(set) var publishLastUid: String?

    var fetchHandler: ((String) async throws -> [Dish])?
    private(set) var fetchCallCount = 0

    func publish(dishes: [Dish], uid: String) async throws -> URL {
        publishCallCount += 1
        publishLastDishes = dishes
        publishLastUid = uid
        if let handler = publishHandler {
            return try await handler(dishes, uid)
        }
        let token = "mock-token-\(publishCallCount)"
        guard let url = URL(string: "https://caloriest-api.comeodore.services/r/\(token)") else {
            throw SharedRecipeError.request(.malformed)
        }
        return url
    }

    func fetch(token: String) async throws -> [Dish] {
        fetchCallCount += 1
        if let handler = fetchHandler {
            return try await handler(token)
        }
        return []
    }

    func deleteOwned(uid: String) async throws {}
}
