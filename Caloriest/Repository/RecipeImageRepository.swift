import Foundation
import OSLog

protocol RecipeImageRepositoryProtocol: Sendable {

    func upload(jpegData: Data) async throws -> UploadedRecipeImage
    func delete(id: String) async
}

struct RecipeImageRepository: RecipeImageRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositoryRecipeImage)

    private let client: RecipeImageClientProtocol
    private let tokenProvider: @Sendable () async throws -> String?

    nonisolated init(
        client: RecipeImageClientProtocol = RecipeImageClient(),
        tokenProvider: @escaping @Sendable () async throws -> String? = SessionToken.current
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
        } catch let failure as ProxyError {
            Self.logger.error("[RecipeImage] upload failed: \(String(describing: failure), privacy: .public)")
            throw failure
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

    private func idToken() async throws -> String {
        do {
            guard let token = try await tokenProvider() else {
                Self.logger.error("[RecipeImage] no signed-in user for ID token")
                throw ProxyError.signInAgain
            }
            return token
        } catch let error as ProxyError {
            throw error
        } catch {
            Self.logger.error("[RecipeImage] ID token fetch failed msg=\(error.localizedDescription, privacy: .public)")
            throw ProxyError.offline
        }
    }
}
