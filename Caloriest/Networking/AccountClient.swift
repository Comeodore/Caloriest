@preconcurrency import Alamofire
import Foundation

struct AccountClient {

    nonisolated enum Answer: Equatable {
        case erased
        case incomplete
        case unsupported
    }

    private nonisolated struct Body: Decodable {
        let deleted: Bool
    }

    private let base: String
    private let session: Session
    private let limit: TimeInterval

    nonisolated init(
        baseURL: String = ProxyAPI.baseURL,
        session: Session = ProxyAPI.session,
        limit: TimeInterval = 60
    ) {
        base = baseURL
        self.session = session
        self.limit = limit
    }

    func erase(bearer: String) async throws -> Answer {
        let response = await session.request(
            "\(base)/v1/account",
            method: .delete,
            headers: [.authorization(bearerToken: bearer)],
            requestModifier: { $0.timeoutInterval = limit }
        )
        .serializingDecodable(Body.self)
        .response
        switch response.response?.statusCode {
        case .none:
            throw ProxyError(response.error ?? URLError(.unknown))
        case 200 where response.value?.deleted == true:
            return .erased
        case 200, 503:
            return .incomplete
        default:
            return .unsupported
        }
    }
}
