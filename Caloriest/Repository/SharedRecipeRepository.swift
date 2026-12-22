import Foundation
import OSLog

nonisolated enum SharedRecipeError: Error, Equatable {
    case request(ProxyError)
    case notFound
    case expired
    case newerVersion
    case invalidPayload
    case tooLarge
}

protocol SharedRecipeRepositoryProtocol {

    func publish(dishes: [Dish], uid: String) async throws -> URL
    func fetch(token: String) async throws -> [Dish]
    func deleteOwned(uid: String) async throws
}

struct SharedRecipeRepository: SharedRecipeRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositorySharedRecipe)

    private let client: RecipeShareClientProtocol
    private let tokenProvider: @Sendable () async throws -> String?

    nonisolated init(
        client: RecipeShareClientProtocol = RecipeShareClient(),
        tokenProvider: @escaping @Sendable () async throws -> String? = IDTokenSource.current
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

        let envelope = RecipeShareEnvelope(dishes: dishes)
        do {
            _ = try RecipeShareCodec.dishes(from: envelope)
        } catch {
            Self.logger.error("[SharedRecipe] publish rejected: \(String(describing: error), privacy: .public)")
            throw SharedRecipeError.invalidPayload
        }
        let bearer = try await idToken()

        do {
            let token = try await client.publish(envelope: envelope, bearer: bearer)
            guard let url = RecipeShareLinkBuilder.universalLink(token: token) else {
                Self.logger
                    .error("[SharedRecipe] publish failed: could not build universal link token=\(token, privacy: .private)")
                throw SharedRecipeError.request(.malformed)
            }
            Self.logger.notice("[SharedRecipe] publish acked token=\(token, privacy: .private)")
            return url
        } catch let failure as ProxyError {
            throw Self.map(failure, context: "publish")
        }
    }

    func fetch(token: String) async throws -> [Dish] {
        let envelope: RecipeShareEnvelope
        do {
            envelope = try await client.fetch(token: token)
        } catch let failure as ProxyError {
            throw Self.map(failure, context: "fetch")
        }

        do {
            let dishes = try RecipeShareCodec.dishes(from: envelope)
            Self.logger
                .notice("[SharedRecipe] fetch success token=\(token, privacy: .private) recipes=\(dishes.count, privacy: .public)")
            return dishes
        } catch RecipeShareError.unsupportedVersion {
            throw SharedRecipeError.newerVersion
        } catch {
            Self.logger
                .error(
                    "[SharedRecipe] fetch sanitize failed token=\(token, privacy: .private) msg=\(String(describing: error), privacy: .public)"
                )
            throw SharedRecipeError.invalidPayload
        }
    }

    func deleteOwned(uid: String) async throws {
        do {
            let bearer = try await idToken()
            try await client.deleteOwned(bearer: bearer)
            Self.logger.notice("[SharedRecipe] deleteOwned success uid=\(uid, privacy: .private)")
        } catch {
            Self.logger
                .error(
                    "[SharedRecipe] deleteOwned failed uid=\(uid, privacy: .private) msg=\(String(describing: error), privacy: .public)"
                )
            throw error
        }
    }

    private func idToken() async throws -> String {
        do {
            guard let token = try await tokenProvider() else {
                Self.logger.error("[SharedRecipe] no signed-in user for ID token")
                throw SharedRecipeError.request(.signInAgain)
            }
            return token
        } catch let error as SharedRecipeError {
            throw error
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            Self.logger
                .error("[SharedRecipe] ID token fetch failed msg=\(error.localizedDescription, privacy: .public)")
            throw SharedRecipeError.request(.offline)
        }
    }

    private static func map(_ failure: ProxyError, context: String) -> SharedRecipeError {
        logger.error("[SharedRecipe] \(context, privacy: .public) failed: \(String(describing: failure), privacy: .public)")
        return switch failure {
        case .refused(status: 400): .invalidPayload
        case .refused(status: 404): .notFound
        case .refused(status: 410): .expired
        case .refused(status: 413): .tooLarge
        default: .request(failure)
        }
    }
}
