@preconcurrency import Alamofire
import Foundation
import OSLog

nonisolated enum RecipeShareNetworkError: Error, Equatable {
    case offline
    case unauthorized
    case notFound
    case expired
    case server
    case malformed
}

protocol RecipeShareClientProtocol: Sendable {
    func publish(envelope: RecipeShareEnvelope, bearer: String) async throws -> String
    func fetch(token: String) async throws -> RecipeShareEnvelope
    func deleteOwned(bearer: String) async throws
}

struct RecipeShareClient: RecipeShareClientProtocol {

    private nonisolated struct PublishResponse: Decodable {
        let token: String
    }

    nonisolated static let logger: Logger = .caloriest(.networkingShare)

    private let base: String
    private let session: Session

    nonisolated init(baseURL: String = ProxyAPI.baseURL, session: Session = ProxyAPI.session) {
        base = baseURL
        self.session = session
    }

    func publish(envelope: RecipeShareEnvelope, bearer: String) async throws -> String {
        let request = session.request(
            "\(base)/v1/recipe-share",
            method: .post,
            parameters: envelope,
            encoder: JSONParameterEncoder.default,
            headers: ["Authorization": "Bearer \(bearer)"]
        )
        .validate(statusCode: [200, 201])
        .serializingDecodable(PublishResponse.self)
        let response = await request.response
        do {
            let value = try response.result.get()
            return value.token
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.mapError(error, status: response.response?.statusCode)
        }
    }

    func fetch(token: String) async throws -> RecipeShareEnvelope {
        let request = session.request("\(base)/v1/recipe-share/\(token)")
            .validate(statusCode: [200, 404, 410])
            .serializingDecodable(RecipeShareEnvelope.self)
        let response = await request.response
        if let status = response.response?.statusCode {
            if status == 404 { throw RecipeShareNetworkError.notFound }
            if status == 410 { throw RecipeShareNetworkError.expired }
        }
        do {
            return try response.result.get()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.mapError(error, status: response.response?.statusCode)
        }
    }

    func deleteOwned(bearer: String) async throws {
        let request = session.request(
            "\(base)/v1/recipe-share",
            method: .delete,
            headers: ["Authorization": "Bearer \(bearer)"]
        )
        .validate(statusCode: 200..<300)
        .serializingData()
        let response = await request.response
        do {
            _ = try response.result.get()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.mapError(error, status: response.response?.statusCode)
        }
    }

    nonisolated static func mapError(_ error: Error, status: Int?) -> RecipeShareNetworkError {
        if let status {
            switch status {
            case 401, 403: return .unauthorized
            case 404: return .notFound
            case 410: return .expired
            case 500...599: return .server
            default: break
            }
        }
        if let af = error as? AFError {
            switch af {
            case let .responseValidationFailed(reason):
                if case let .unacceptableStatusCode(code) = reason {
                    switch code {
                    case 401, 403: return .unauthorized
                    case 404: return .notFound
                    case 410: return .expired
                    case 500...599: return .server
                    default: return .malformed
                    }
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
}
