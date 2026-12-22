@preconcurrency import Alamofire
import Foundation

nonisolated enum ProxyError: Error, Equatable {
    case offline
    case slow
    case unreachable
    case sourcesUnavailable
    case signInAgain
    case rateLimited(retryAfter: Int?)
    case refused(status: Int)
    case malformed

    private struct Body: Decodable {
        let error: String?
    }

    init(_ error: Error, response: HTTPURLResponse? = nil, data: Data? = nil) {
        let network = error.asAFError
        if let known = (error as? ProxyError) ?? (network?.underlyingError as? ProxyError) {
            self = known
        } else if let status = response?.statusCode ?? network?.responseCode, !(200..<300).contains(status) {
            self.init(status: status, response: response, data: data)
        } else if let code = ((network?.underlyingError ?? error) as? URLError)?.code {
            self.init(code)
        } else {
            self = .malformed
        }
    }

    private init(status: Int, response: HTTPURLResponse?, data: Data?) {
        let name = data.flatMap { try? JSONDecoder().decode(Body.self, from: $0) }?.error
        switch status {
        case 401:
            self = .signInAgain
        case 429:
            self = .rateLimited(retryAfter: response?.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init))
        case 408, 504:
            self = .slow
        case 500...599:
            self = name == "sources_unavailable" ? .sourcesUnavailable : .unreachable
        default:
            self = .refused(status: status)
        }
    }

    private init(_ code: URLError.Code) {
        switch code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
            self = .offline
        case .timedOut:
            self = .slow
        default:
            self = .unreachable
        }
    }

    var message: String {
        switch self {
        case .offline:
            String(localized: "You're offline. Your own products still work.")
        case .slow:
            String(localized: "This is taking too long. Try again.")
        case .unreachable:
            String(localized: "The server isn't answering. Try again in a few minutes.")
        case .sourcesUnavailable:
            String(localized: "Food sources are unavailable right now. Try again in a few minutes.")
        case .signInAgain:
            String(localized: "Your session has ended. Sign out in Profile, then sign in again.")
        case let .rateLimited(seconds):
            if let seconds, seconds > 0 {
                String(localized: "Too many requests. Try again in \(Self.waitingTime(seconds)).")
            } else {
                String(localized: "Too many requests. Try again later.")
            }
        case .refused, .malformed:
            String(localized: "Something went wrong. Try again.")
        }
    }

    private static func waitingTime(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide, maximumUnitCount: 1))
    }
}

nonisolated extension DataResponse where Failure == AFError {

    func proxyValue() throws -> Success {
        switch result {
        case let .success(value):
            return value
        case let .failure(error) where error.isCancellation:
            throw CancellationError()
        case let .failure(error):
            throw ProxyError(error, response: response, data: data)
        }
    }
}
