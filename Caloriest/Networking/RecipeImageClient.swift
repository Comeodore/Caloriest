@preconcurrency import Alamofire
import Foundation

nonisolated struct UploadedRecipeImage: Decodable, Equatable {
    let id: String
    let url: String
}

nonisolated enum RecipeImageNetworkError: Error, Equatable {
    case offline
    case unauthorized
    case tooLarge
    case unsupportedType
    case quotaExceeded
    case server
    case malformed
}

protocol RecipeImageClientProtocol: Sendable {
    func upload(jpegData: Data, bearer: String) async throws -> UploadedRecipeImage
    func copy(id: String, bearer: String) async throws -> UploadedRecipeImage
    func delete(id: String, bearer: String) async throws -> Bool
    func deleteAllOwned(bearer: String) async throws -> Int
}

struct RecipeImageClient: RecipeImageClientProtocol {

    private nonisolated struct DeleteOneResponse: Decodable {
        let deleted: Bool
    }

    private nonisolated struct DeleteAllResponse: Decodable {
        let deleted: Int
    }

    private let base: String
    private let session: Session
    private let uploadLimit: Duration

    nonisolated init(
        baseURL: String = ProxyAPI.baseURL,
        session: Session = ProxyAPI.session,
        uploadLimit: Duration = .seconds(60)
    ) {
        base = baseURL
        self.session = session
        self.uploadLimit = uploadLimit
    }

    func upload(jpegData: Data, bearer: String) async throws -> UploadedRecipeImage {
        do {
            return try await ProxyDeadline.run(uploadLimit) {
                try await session.upload(
                    jpegData,
                    to: "\(base)/v1/recipe-image",
                    method: .post,
                    headers: [
                        "Authorization": "Bearer \(bearer)",
                        "Content-Type": "image/jpeg"
                    ]
                )
                .validate(statusCode: [200, 201])
                .serializingDecodable(UploadedRecipeImage.self)
                .value
            }
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            throw Self.mapError(error)
        }
    }

    func copy(id: String, bearer: String) async throws -> UploadedRecipeImage {
        do {
            return try await session.request(
                "\(base)/v1/recipe-image/\(id)/copy",
                method: .post,
                headers: ["Authorization": "Bearer \(bearer)"]
            )
            .validate(statusCode: [200, 201])
            .serializingDecodable(UploadedRecipeImage.self)
            .value
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            throw Self.mapError(error)
        }
    }

    func delete(id: String, bearer: String) async throws -> Bool {
        do {
            return try await session.request(
                "\(base)/v1/recipe-image/\(id)",
                method: .delete,
                headers: ["Authorization": "Bearer \(bearer)"]
            )
            .validate(statusCode: 200..<300)
            .serializingDecodable(DeleteOneResponse.self)
            .value
            .deleted
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            throw Self.mapError(error)
        }
    }

    func deleteAllOwned(bearer: String) async throws -> Int {
        do {
            return try await session.request(
                "\(base)/v1/recipe-image",
                method: .delete,
                headers: ["Authorization": "Bearer \(bearer)"]
            )
            .validate(statusCode: 200..<300)
            .serializingDecodable(DeleteAllResponse.self)
            .value
            .deleted
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            throw Self.mapError(error)
        }
    }

    nonisolated static func mapError(_ error: Error) -> RecipeImageNetworkError {
        switch ProxyError(error) {
        case .offline, .slow: .offline
        case .unreachable, .sourcesUnavailable: error.asAFError?.responseCode == nil ? .offline : .server
        case .signInAgain, .refused(403): .unauthorized
        case .rateLimited: .quotaExceeded
        case .refused(413): .tooLarge
        case .refused(415): .unsupportedType
        case .refused, .malformed: .malformed
        }
    }
}
