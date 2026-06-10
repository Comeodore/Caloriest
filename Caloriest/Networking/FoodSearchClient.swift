@preconcurrency import Alamofire
import Foundation
import OSLog

nonisolated struct FoodSearchHit: Codable, Hashable {
    let id: String?
    let slug: String
    let name: String
    let brand: String?
    let kcal100: Double?
    let unit: String?
    let isLiquid: Bool?
    let hasImage: Bool?
}

nonisolated struct ProxyMacros: Codable, Hashable {
    let kcal: Double?
    let protein: Double?
    let fat: Double?
    let carbs: Double?
}

nonisolated struct FoodProduct: Codable, Hashable {
    let found: Bool
    let cached: Bool?
    let source: String?
    let barcode: String?
    let slug: String?
    let name: String?
    let brand: String?
    let isLiquid: Bool?
    let unit: String?
    let defaultServingG: Double?
    let servingName: String?
    let emoji: String?
    let per100g: ProxyMacros
}

private nonisolated struct SearchEnvelope: Codable {
    let query: String?
    let page: Int?
    let count: Int?
    let items: [FoodSearchHit]
}

nonisolated enum FoodSearchError: Error, Equatable, LocalizedError {
    case offline
    case proxyUnavailable
    case rateLimited
    case malformed
    case unknown(NSError)

    var errorDescription: String? {
        switch self {
        case .offline:
            "You're offline. Library, Recent, and Favorites still work."
        case .proxyUnavailable:
            "Couldn't reach the food service. Try again."
        case .rateLimited:
            "AI suggestions are paused for now. Try again later."
        case .malformed:
            "Got an unexpected response. Try again."
        case .unknown:
            "Something went wrong. Try again."
        }
    }
}

protocol FoodSearchClientProtocol: Sendable {
    func search(query: String, page: Int) async throws -> [FoodSearchHit]
    func product(slug: String, name: String?, brand: String?) async throws -> FoodProduct?
    func barcode(_ ean: String) async throws -> FoodProduct?
    func aiLookup(query: String) async throws -> FoodProduct?
}

extension FoodSearchClientProtocol {
    func search(query: String) async throws -> [FoodSearchHit] {
        try await search(query: query, page: 0)
    }
}

struct FoodSearchClient: FoodSearchClientProtocol {

    nonisolated static let logger: Logger = .caloriest(.networkingFood)
    nonisolated static let defaultBaseURL = "https://caloriest-api.comeodore.services"

    private let base: String
    private let session: Session
    private let aiSession: Session

    nonisolated init(baseURL: String = FoodSearchClient.defaultBaseURL, session: Session? = nil) {
        base = baseURL
        if let session {
            self.session = session
            aiSession = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 15
            config.waitsForConnectivity = true
            self.session = Session(configuration: config, eventMonitors: [FoodEventMonitor()])

            let aiConfig = URLSessionConfiguration.default
            aiConfig.timeoutIntervalForRequest = 30
            aiConfig.waitsForConnectivity = true
            aiSession = Session(configuration: aiConfig, eventMonitors: [FoodEventMonitor()])
        }
    }

    func search(query: String, page: Int = 0) async throws -> [FoodSearchHit] {
        do {
            let envelope = try await session.request(
                "\(base)/v1/search",
                parameters: ["q": query, "page": page]
            )
            .validate(statusCode: 200..<300)
            .serializingDecodable(SearchEnvelope.self)
            .value
            return envelope.items
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.mapError(error)
        }
    }

    func product(slug: String, name: String?, brand: String?) async throws -> FoodProduct? {
        var params: [String: String] = ["slug": slug]
        if let name { params["name"] = name }
        if let brand { params["brand"] = brand }
        return try await fetchProduct("\(base)/v1/product", params)
    }

    func barcode(_ ean: String) async throws -> FoodProduct? {
        try await fetchProduct("\(base)/v1/barcode/\(ean)", [:])
    }

    func aiLookup(query: String) async throws -> FoodProduct? {
        let request = aiSession.request("\(base)/v1/ai", parameters: ["q": query])
            .validate(statusCode: [200, 404])
            .serializingDecodable(FoodProduct.self)
        let response = await request.response
        if response.response?.statusCode == 404 { return nil }
        do {
            let product = try response.result.get()
            return product.found ? product : nil
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.mapError(error)
        }
    }

    private func fetchProduct(_ url: String, _ params: [String: String]) async throws -> FoodProduct? {
        let request = session.request(url, parameters: params)
            .validate(statusCode: [200, 404])
            .serializingDecodable(FoodProduct.self)
        let response = await request.response
        if response.response?.statusCode == 404 { return nil }
        do {
            return try response.result.get()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.mapError(error)
        }
    }

    nonisolated static func mapError(_ error: Error) -> FoodSearchError {
        if let af = error as? AFError {
            switch af {
            case let .responseValidationFailed(reason):
                if case let .unacceptableStatusCode(code) = reason {
                    if code == 429 { return .rateLimited }
                    if code >= 500 { return .proxyUnavailable }
                }
                return .unknown(af as NSError)
            case .responseSerializationFailed:
                return .malformed
            case let .sessionTaskFailed(underlying):
                if let urlError = underlying as? URLError {
                    let offlineCodes: [URLError.Code] = [
                        .notConnectedToInternet, .timedOut, .networkConnectionLost
                    ]
                    if offlineCodes.contains(urlError.code) { return .offline }
                    if urlError.code == .cannotFindHost || urlError.code == .cannotConnectToHost {
                        return .proxyUnavailable
                    }
                }
                return .unknown(af as NSError)
            default:
                return .unknown(af as NSError)
            }
        }
        return .unknown(error as NSError)
    }
}

final class FoodEventMonitor: EventMonitor {

    let queue = DispatchQueue(label: "com.caloriest.food-event-monitor")

    func requestDidResume(_ request: Request) {
        let method = request.request?.httpMethod ?? "GET"
        let url = request.request?.url?.absoluteString ?? "—"
        FoodSearchClient.logger.info("[Food] → \(method, privacy: .public) \(url, privacy: .public)")
    }

    func request(
        _ request: DataRequest,
        didParseResponse response: DataResponse<some Any, AFError>
    ) {
        let url = request.request?.url?.absoluteString ?? "—"
        switch response.result {
        case .success:
            let code = response.response?.statusCode ?? -1
            let ms = Int((response.metrics?.taskInterval.duration ?? 0) * 1000)
            FoodSearchClient.logger
                .info("[Food] ← \(code, privacy: .public) \(url, privacy: .public) \(ms, privacy: .public)ms")
        case let .failure(error):
            FoodSearchClient.logger.error("[Food] × \(url, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}
