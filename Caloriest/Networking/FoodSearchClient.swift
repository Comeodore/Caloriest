@preconcurrency import Alamofire
import Foundation
import OSLog

nonisolated struct FoodSearchHit: Codable, Hashable {
    let id: String?
    let slug: String
    let name: String
    let brand: String?
    let kcal100: Double?
    let protein100: Double?
    let fat100: Double?
    let carbs100: Double?
    let unit: String?
    let isLiquid: Bool?
    let source: String?
    let imageURL: String?
}

nonisolated struct ProxyMacros: Codable, Hashable {
    let kcal: Double?
    let protein: Double?
    let fat: Double?
    let carbs: Double?
}

nonisolated extension ProxyMacros {
    var cached: CachedMacros {
        CachedMacros(kcal: kcal ?? 0, p: protein ?? 0, f: fat ?? 0, c: carbs ?? 0)
    }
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
    let imageURL: String?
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
            "You're offline. Library and Recent still work."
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

    private let base: String
    private let session: Session
    private let tokenProvider: @Sendable () async throws -> String?

    nonisolated init(
        baseURL: String = ProxyAPI.baseURL,
        session: Session = ProxyAPI.session,
        tokenProvider: @escaping @Sendable () async throws -> String? = { nil }
    ) {
        base = baseURL
        self.session = session
        self.tokenProvider = tokenProvider
    }

    func search(query: String, page: Int = 0) async throws -> [FoodSearchHit] {
        let headers = try await bearerHeaders()
        do {
            let envelope = try await session.request(
                "\(base)/v1/search",
                parameters: ["q": query, "page": page],
                headers: headers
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
        let headers = try await bearerHeaders()
        let request = session.request("\(base)/v1/ai", parameters: ["q": query], headers: headers)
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
        let headers = try await bearerHeaders()
        let request = session.request(url, parameters: params, headers: headers)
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

    private func bearerHeaders() async throws -> HTTPHeaders {
        let token: String?
        do {
            token = try await tokenProvider()
        } catch {
            Self.logger.warning("[Food] ID token fetch failed: \(error.localizedDescription, privacy: .public)")
            throw FoodSearchError.offline
        }
        guard let token else {
            Self.logger.warning("[Food] no signed-in user for ID token")
            throw FoodSearchError.offline
        }
        return ["Authorization": "Bearer \(token)"]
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
