@preconcurrency import Alamofire
import Foundation
import OSLog

nonisolated struct FoodSearchHit: Codable, Hashable {
    let slug: String
    let name: String
    let brand: String?
    let kcal100: Double?
    let protein100: Double?
    let fat100: Double?
    let carbs100: Double?
    let isLiquid: Bool?
    let defaultServingG: Double?
    let source: String?
    let imageURL: String?
    var barcode: String?
    var packageG: Double?
}

nonisolated extension FoodSearchHit {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let source = try values.decodeIfPresent(String.self, forKey: .source)
        try self.init(
            slug: values.decode(String.self, forKey: .slug),
            name: values.decode(String.self, forKey: .name),
            brand: values.decodeIfPresent(String.self, forKey: .brand),
            kcal100: values.decodeIfPresent(Double.self, forKey: .kcal100),
            protein100: values.decodeIfPresent(Double.self, forKey: .protein100),
            fat100: values.decodeIfPresent(Double.self, forKey: .fat100),
            carbs100: values.decodeIfPresent(Double.self, forKey: .carbs100),
            isLiquid: values.decodeIfPresent(Bool.self, forKey: .isLiquid),
            defaultServingG: FoodSource(wire: source).serving(values.decodeIfPresent(Double.self, forKey: .defaultServingG)),
            source: source,
            imageURL: values.decodeIfPresent(String.self, forKey: .imageURL),
            barcode: values.decodeIfPresent(String.self, forKey: .barcode),
            packageG: values.decodeIfPresent(Double.self, forKey: .packageG)
        )
    }
}

private nonisolated extension FoodSource {
    func serving(_ grams: Double?) -> Double? {
        self == .gemini ? grams : nil
    }
}

nonisolated struct ProxyMacros: Codable, Hashable {
    let kcal: Double?
    let protein: Double?
    let fat: Double?
    let carbs: Double?
}

nonisolated extension ProxyMacros {
    static let unknown = ProxyMacros(kcal: nil, protein: nil, fat: nil, carbs: nil)

    var complete: CachedMacros? {
        guard let kcal, let protein, let fat, let carbs else { return nil }
        return CachedMacros(kcal: kcal, p: protein, f: fat, c: carbs)
    }
}

nonisolated struct FoodProduct: Codable, Hashable {
    let found: Bool
    let source: String?
    let barcode: String?
    let slug: String?
    let name: String?
    let brand: String?
    let isLiquid: Bool?
    let defaultServingG: Double?
    let imageURL: String?
    let per100g: ProxyMacros
    var packageG: Double?
    var partial: Bool?
    var reason: String?
}

nonisolated extension FoodProduct {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let source = try values.decodeIfPresent(String.self, forKey: .source)
        try self.init(
            found: values.decodeIfPresent(Bool.self, forKey: .found) ?? false,
            source: source,
            barcode: values.decodeIfPresent(String.self, forKey: .barcode),
            slug: values.decodeIfPresent(String.self, forKey: .slug),
            name: values.decodeIfPresent(String.self, forKey: .name),
            brand: values.decodeIfPresent(String.self, forKey: .brand),
            isLiquid: values.decodeIfPresent(Bool.self, forKey: .isLiquid),
            defaultServingG: FoodSource(wire: source).serving(values.decodeIfPresent(Double.self, forKey: .defaultServingG)),
            imageURL: values.decodeIfPresent(String.self, forKey: .imageURL),
            per100g: values.decodeIfPresent(ProxyMacros.self, forKey: .per100g) ?? .unknown,
            packageG: values.decodeIfPresent(Double.self, forKey: .packageG),
            partial: values.decodeIfPresent(Bool.self, forKey: .partial),
            reason: values.decodeIfPresent(String.self, forKey: .reason)
        )
    }
}

nonisolated struct FoodSearchPage {
    let items: [FoodSearchHit]
    var partial = false
}

private nonisolated struct SearchEnvelope: Decodable {
    let items: [FoodSearchHit]?
    let partial: Bool?
}

protocol FoodSearchClientProtocol: Sendable {
    func search(query: String, page: Int) async throws -> FoodSearchPage
    func product(slug: String) async throws -> FoodProduct?
    func barcode(_ ean: String) async throws -> FoodProduct?
    func aiLookup(query: String) async throws -> FoodProduct?
}

struct FoodSearchClient: FoodSearchClientProtocol {

    nonisolated struct Limits {
        var search: Duration = .seconds(12)
        var product: Duration = .seconds(12)
        var barcode: Duration = .seconds(25)
        var ai: Duration = .seconds(30)
    }

    nonisolated static let logger: Logger = .caloriest(.networkingFood)

    private let base: String
    private let session: Session
    private let limits: Limits
    private let tokenProvider: @Sendable () async throws -> String?

    nonisolated init(
        baseURL: String = ProxyAPI.baseURL,
        session: Session = ProxyAPI.session,
        limits: Limits = Limits(),
        tokenProvider: @escaping @Sendable () async throws -> String? = { nil }
    ) {
        base = baseURL
        self.session = session
        self.limits = limits
        self.tokenProvider = tokenProvider
    }

    func search(query: String, page: Int = 0) async throws -> FoodSearchPage {
        let response: DataResponse<SearchEnvelope, AFError> = try await get(
            "/v1/search", ["q": query, "page": page], accepting: [200, 404], within: limits.search
        )
        let envelope = try response.proxyValue()
        let partial = envelope.partial == true
        guard let items = envelope.items ?? (partial ? [] : nil) else { throw ProxyError.malformed }
        return FoodSearchPage(items: items, partial: partial)
    }

    func product(slug: String) async throws -> FoodProduct? {
        try await fetchProduct("/v1/product", ["slug": slug], within: limits.product)
    }

    func barcode(_ ean: String) async throws -> FoodProduct? {
        guard BarcodeFormat.canBeLookedUp(ean) else { return nil }
        return try await fetchProduct("/v1/barcode/\(ean)", [:], within: limits.barcode)
    }

    func aiLookup(query: String) async throws -> FoodProduct? {
        guard let product = try await fetchProduct("/v1/ai", ["q": query], within: limits.ai), product.found else { return nil }
        return product
    }

    private func fetchProduct(_ path: String, _ parameters: Parameters, within limit: Duration) async throws -> FoodProduct? {
        let response: DataResponse<FoodProduct, AFError> = try await get(
            path, parameters, accepting: [200, 404], within: limit
        )
        guard response.response?.statusCode == 404 else { return try response.proxyValue() }
        guard let miss = response.value, miss.reason == "no_macros" || miss.partial == true else { return nil }
        return miss
    }

    private func get<Value: Decodable & Sendable>(
        _ path: String,
        _ parameters: Parameters,
        accepting statusCodes: [Int],
        within limit: Duration
    ) async throws -> DataResponse<Value, AFError> {
        try await ProxyDeadline.run(limit) {
            try await session.request("\(base)\(path)", parameters: parameters, headers: bearerHeaders())
                .validate(statusCode: statusCodes)
                .serializingDecodable(Value.self)
                .response
        }
    }

    private func bearerHeaders() async throws -> HTTPHeaders {
        let token: String?
        do {
            token = try await tokenProvider()
        } catch where error.isCancellation {
            throw CancellationError()
        } catch {
            Self.logger.warning("[Food] ID token fetch failed: \(error.localizedDescription, privacy: .public)")
            throw ProxyError.offline
        }
        guard let token else {
            Self.logger.warning("[Food] no signed-in user for ID token")
            throw ProxyError.signInAgain
        }
        return [.authorization(bearerToken: token)]
    }
}
