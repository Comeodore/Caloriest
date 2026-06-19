import Foundation
import OSLog

final nonisolated class UITestSharedRecipeRepository: SharedRecipeRepositoryProtocol {

    private static let logger: Logger = .caloriest(.repositorySharedRecipe)

    func publish(dishes: [Dish], uid: String) async throws -> URL {
        let token = "uitest-token-\(UUID().uuidString)"
        Self.logger
            .info("[SharedRecipe] UITestSharedRecipeRepository.publish recipes=\(dishes.count, privacy: .public)")
        guard let url = RecipeShareLinkBuilder.universalLink(token: token) else {
            throw SharedRecipeError.malformed
        }
        return url
    }

    func fetch(token: String) async throws -> [Dish] {
        Self.logger.info("[SharedRecipe] UITestSharedRecipeRepository.fetch token=\(token, privacy: .private)")
        throw SharedRecipeError.notFound
    }

    func deleteOwned(uid: String) async {
        Self.logger.info("[SharedRecipe] UITestSharedRecipeRepository.deleteOwned uid=\(uid, privacy: .private)")
    }
}
