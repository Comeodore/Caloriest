@preconcurrency import Alamofire
import Foundation
import os

nonisolated final class ProxyTokenRefresher: RequestInterceptor {

    private struct Refusal: Decodable {
        let error: String?
    }

    private let refreshToken: @Sendable () async throws -> String?
    private let renewed = OSAllocatedUnfairLock<[UUID: String]>(initialState: [:])

    init(refreshToken: @escaping @Sendable () async throws -> String?) {
        self.refreshToken = refreshToken
    }

    func adapt(
        _ urlRequest: URLRequest,
        using state: RequestAdapterState,
        completion: @escaping @Sendable (Result<URLRequest, any Error>) -> Void
    ) {
        guard let token = renewed.withLock({ $0.removeValue(forKey: state.requestID) }) else {
            completion(.success(urlRequest))
            return
        }
        var request = urlRequest
        request.headers.update(.authorization(bearerToken: token))
        completion(.success(request))
    }

    func retry(
        _ request: Request,
        for session: Session,
        dueTo error: any Error,
        completion: @escaping @Sendable (RetryResult) -> Void
    ) {
        guard request.retryCount == 0,
              request.response?.statusCode == 401,
              request.request?.headers["Authorization"] != nil,
              !asksForFreshSignIn(request) else {
            completion(.doNotRetry)
            return
        }
        let id = request.id
        Task {
            do {
                guard let token = try await refreshToken() else {
                    completion(.doNotRetry)
                    return
                }
                renewed.withLock { $0[id] = token }
                completion(.retry)
            } catch {
                completion(.doNotRetryWithError(ProxyError.offline))
            }
        }
    }

    private func asksForFreshSignIn(_ request: Request) -> Bool {
        guard let data = (request as? DataRequest)?.data else { return false }
        return (try? JSONDecoder().decode(Refusal.self, from: data))?.error == "reauth_required"
    }
}
