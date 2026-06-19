@preconcurrency import FirebaseAuth
import Foundation
import OSLog

nonisolated enum SharedRecipeError: Error, Equatable {
    case offline
    case unauthenticated
    case notFound
    case expired
    case malformed
    case invalidPayload
}

protocol SharedRecipeRepositoryProtocol {

    func publish(dishes: [Dish], uid: String) async throws -> URL
    func fetch(token: String) async throws -> [Dish]
    func deleteOwned(uid: String) async
}

struct SharedRecipeRepository: SharedRecipeRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositorySharedRecipe)

    private let client: RecipeShareClientProtocol
    private let tokenProvider: @Sendable () async throws -> String?

    nonisolated init(
        client: RecipeShareClientProtocol = RecipeShareClient(),
        tokenProvider: @escaping @Sendable () async throws -> String? = { try await Auth.auth().currentUser?.getIDToken() }
    ) {
        self.client = client
        self.tokenProvider = tokenProvider
    }

    func publish(dishes: [Dish], uid: String) async throws -> URL {
        guard !dishes.isEmpty else {
            Self.logger.error("[SharedRecipe] publish rejected: empty selection")
            throw SharedRecipeError.invalidPayload
        }
        guard dishes.count <= RecipeShareCodec.maxRecipes else {
            Self.logger
                .error(
                    "[SharedRecipe] publish rejected: count=\(dishes.count, privacy: .public) > \(RecipeShareCodec.maxRecipes, privacy: .public)"
                )
            throw SharedRecipeError.invalidPayload
        }
        for dish in dishes where dish.ingredients.count > RecipeShareCodec.maxIngredientsPerDish {
            Self.logger
                .error(
                    "[SharedRecipe] publish rejected: ingredients=\(dish.ingredients.count, privacy: .public) > \(RecipeShareCodec.maxIngredientsPerDish, privacy: .public)"
                )
            throw SharedRecipeError.invalidPayload
        }

        let clock = ContinuousClock()
        let tokenStart = clock.now
        let bearer = try await idToken()
        let tokenMs = shareTimingMs(clock.now - tokenStart)
        let envelope = RecipeShareEnvelope(dishes: dishes)

        Self.logger
            .info("[SharedRecipe] publish start uid=\(uid, privacy: .private) recipes=\(dishes.count, privacy: .public)")
        do {
            let httpStart = clock.now
            let token = try await client.publish(envelope: envelope, bearer: bearer)
            let httpMs = shareTimingMs(clock.now - httpStart)
            Self.logger
                .info("[SharedRecipe] publish timing: token=\(tokenMs, privacy: .public)ms http=\(httpMs, privacy: .public)ms")
            guard let url = RecipeShareLinkBuilder.universalLink(token: token) else {
                Self.logger
                    .error("[SharedRecipe] publish failed: could not build universal link token=\(token, privacy: .private)")
                throw SharedRecipeError.malformed
            }
            Self.logger.notice("[SharedRecipe] publish acked token=\(token, privacy: .private)")
            return url
        } catch let net as RecipeShareNetworkError {
            throw Self.map(net, context: "publish")
        }
    }

    func fetch(token: String) async throws -> [Dish] {
        Self.logger.info("[SharedRecipe] fetch start token=\(token, privacy: .private)")
        let envelope: RecipeShareEnvelope
        do {
            envelope = try await client.fetch(token: token)
        } catch let net as RecipeShareNetworkError {
            throw Self.map(net, context: "fetch")
        }

        do {
            let dishes = try RecipeShareCodec.dishes(from: envelope)
            Self.logger
                .notice("[SharedRecipe] fetch success token=\(token, privacy: .private) recipes=\(dishes.count, privacy: .public)")
            return dishes
        } catch {
            Self.logger
                .error(
                    "[SharedRecipe] fetch sanitize failed token=\(token, privacy: .private) msg=\(String(describing: error), privacy: .public)"
                )
            throw SharedRecipeError.invalidPayload
        }
    }

    func deleteOwned(uid: String) async {
        Self.logger.info("[SharedRecipe] deleteOwned start uid=\(uid, privacy: .private)")
        do {
            let bearer = try await idToken()
            try await client.deleteOwned(bearer: bearer)
            Self.logger.notice("[SharedRecipe] deleteOwned success uid=\(uid, privacy: .private)")
        } catch {
            Self.logger
                .error(
                    "[SharedRecipe] deleteOwned failed uid=\(uid, privacy: .private) msg=\(String(describing: error), privacy: .public)"
                )
        }
    }

    private func idToken() async throws -> String {
        do {
            guard let token = try await tokenProvider() else {
                Self.logger.error("[SharedRecipe] no signed-in user for ID token")
                throw SharedRecipeError.unauthenticated
            }
            return token
        } catch let error as SharedRecipeError {
            throw error
        } catch {
            Self.logger
                .error("[SharedRecipe] ID token fetch failed msg=\(error.localizedDescription, privacy: .public)")
            throw SharedRecipeError.offline
        }
    }

    private static func map(_ net: RecipeShareNetworkError, context: String) -> SharedRecipeError {
        let mapped: SharedRecipeError = switch net {
        case .offline: .offline
        case .unauthorized: .unauthenticated
        case .notFound: .notFound
        case .expired: .expired
        case .server, .malformed: .malformed
        }
        logger.error("[SharedRecipe] \(context, privacy: .public) network error=\(String(describing: net), privacy: .public)")
        return mapped
    }
}
