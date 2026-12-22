import Foundation
import OSLog

nonisolated enum RecipeImageError: Error, Equatable {
    case offline
    case unauthenticated
    case tooLarge
    case unsupportedType
    case quotaExceeded
    case malformed
}

protocol RecipeImageRepositoryProtocol: Sendable {

    func upload(jpegData: Data) async throws -> UploadedRecipeImage
    func copy(id: String) async throws -> UploadedRecipeImage
    func delete(id: String) async
    func deleteAllOwned(uid: String) async -> Bool
}

struct RecipeImageRepository: RecipeImageRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositoryRecipeImage)

    private let client: RecipeImageClientProtocol
    private let tokenProvider: @Sendable () async throws -> String?

    nonisolated init(
        client: RecipeImageClientProtocol = RecipeImageClient(),
        tokenProvider: @escaping @Sendable () async throws -> String? = IDTokenSource.current
    ) {
        self.client = client
        self.tokenProvider = tokenProvider
    }

    func upload(jpegData: Data) async throws -> UploadedRecipeImage {
        let bearer = try await idToken()
        do {
            let uploaded = try await client.upload(jpegData: jpegData, bearer: bearer)
            Self.logger.notice("[RecipeImage] upload success id=\(uploaded.id, privacy: .private)")
            return uploaded
        } catch let net as RecipeImageNetworkError {
            throw Self.map(net, context: "upload")
        }
    }

    func copy(id: String) async throws -> UploadedRecipeImage {
        let bearer = try await idToken()
        do {
            let copy = try await client.copy(id: id, bearer: bearer)
            FoodImagePipeline.bridgeCache(from: RecipeImageURL.canonical(id: id), to: copy.url)
            return copy
        } catch let net as RecipeImageNetworkError {
            throw Self.map(net, context: "copy")
        }
    }

    func delete(id: String) async {
        do {
            let bearer = try await idToken()
            let deleted = try await client.delete(id: id, bearer: bearer)
            if !deleted {
                Self.logger.warning("[RecipeImage] delete not owned or missing id=\(id, privacy: .private)")
            }
        } catch {
            Self.logger
                .error(
                    "[RecipeImage] delete failed id=\(id, privacy: .private) msg=\(String(describing: error), privacy: .public)"
                )
        }
    }

    func deleteAllOwned(uid: String) async -> Bool {
        do {
            let bearer = try await idToken()
            let count = try await client.deleteAllOwned(bearer: bearer)
            Self.logger
                .notice("[RecipeImage] deleteAllOwned success uid=\(uid, privacy: .private) count=\(count, privacy: .public)")
            return true
        } catch {
            Self.logger
                .error(
                    "[RecipeImage] deleteAllOwned failed uid=\(uid, privacy: .private) msg=\(String(describing: error), privacy: .public)"
                )
            return false
        }
    }

    private func idToken() async throws -> String {
        do {
            guard let token = try await tokenProvider() else {
                Self.logger.error("[RecipeImage] no signed-in user for ID token")
                throw RecipeImageError.unauthenticated
            }
            return token
        } catch let error as RecipeImageError {
            throw error
        } catch {
            Self.logger.error("[RecipeImage] ID token fetch failed msg=\(error.localizedDescription, privacy: .public)")
            throw RecipeImageError.offline
        }
    }

    private static func map(_ net: RecipeImageNetworkError, context: String) -> RecipeImageError {
        let mapped: RecipeImageError = switch net {
        case .offline: .offline
        case .unauthorized: .unauthenticated
        case .tooLarge: .tooLarge
        case .unsupportedType: .unsupportedType
        case .quotaExceeded: .quotaExceeded
        case .server, .malformed: .malformed
        }
        logger.error("[RecipeImage] \(context, privacy: .public) network error=\(String(describing: net), privacy: .public)")
        return mapped
    }
}
