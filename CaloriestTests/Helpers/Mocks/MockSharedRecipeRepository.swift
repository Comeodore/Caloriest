import Foundation
@testable import Caloriest

final nonisolated class MockSharedRecipeRepository: SharedRecipeRepositoryProtocol {

    var inviteHandler: (([Dish]) async throws -> URL)?
    private(set) var invitedDishes: [Dish] = []

    var invitationHandler: ((String) async throws -> SharedRecipes)?
    private(set) var askedTokens: [String] = []

    var acceptHandler: ((String) async throws -> Void)?
    private(set) var acceptedTokens: [String] = []

    func invite(to dishes: [Dish]) async throws -> URL {
        invitedDishes = dishes
        if let inviteHandler { return try await inviteHandler(dishes) }
        guard let url = RecipeShareLinkBuilder.universalLink(token: "mock-token") else { throw SharedRecipeError.request(.malformed) }
        return url
    }

    func invitation(token: String) async throws -> SharedRecipes {
        askedTokens.append(token)
        return try await invitationHandler?(token) ?? .makeMock()
    }

    func accept(token: String) async throws {
        acceptedTokens.append(token)
        try await acceptHandler?(token)
    }
}

extension SharedRecipes {

    static func makeMock(_ standings: Standing..., name: String = "Borscht") -> SharedRecipes {
        let standings = standings.isEmpty ? [.new] : standings
        return SharedRecipes(offers: standings.map { Offer(standing: $0, dish: .makeMock(name: name)) })
    }
}
