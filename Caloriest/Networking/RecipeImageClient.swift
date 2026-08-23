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

    nonisolated init(baseURL: String = ProxyAPI.baseURL, session: Session = ProxyAPI.session) {
        base = baseURL
        self.session = session
    }

    func upload(jpegData: Data, bearer: String) async throws -> UploadedRecipeImage {
        do {
            return try await session.upload(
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
        } catch is CancellationError {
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
        } catch is CancellationError {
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
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.mapError(error)
        }
    }

    nonisolated static func mapError(_ error: Error) -> RecipeImageNetworkError {
        if let af = error as? AFError {
            switch af {
            case let .responseValidationFailed(reason):
                if case let .unacceptableStatusCode(code) = reason {
                    return mapStatus(code) ?? .malformed
                }
                return .malformed
            case .responseSerializationFailed:
                return .malformed
            case let .sessionTaskFailed(underlying):
                if let urlError = underlying as? URLError {
                    let offlineCodes: [URLError.Code] = [
                        .notConnectedToInternet, .timedOut, .networkConnectionLost,
                        .cannotFindHost, .cannotConnectToHost
                    ]
                    if offlineCodes.contains(urlError.code) { return .offline }
                }
                return .malformed
            default:
                return .malformed
            }
        }
        return .malformed
    }

    private nonisolated static func mapStatus(_ status: Int) -> RecipeImageNetworkError? {
        switch status {
        case 401, 403: .unauthorized
        case 413: .tooLarge
        case 415: .unsupportedType
        case 429: .quotaExceeded
        case 500...599: .server
        default: nil
        }
    }
}
