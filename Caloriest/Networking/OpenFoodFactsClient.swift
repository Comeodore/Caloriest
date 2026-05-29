@preconcurrency import Alamofire
import Foundation
import OSLog

enum OFFError: Error, LocalizedError {

    case rateLimited
    case notFound(barcode: String)
    case noKcalData
    case offline
    case transport(message: String)

    var errorDescription: String? {
        switch self {
        case .rateLimited:
            "Open Food Facts is rate-limited. Try again in 60 s."
        case let .notFound(barcode):
            "Couldn't find barcode \(barcode)."
        case .noKcalData:
            "No kcal data on this product — try a different one or use Quick Add."
        case .offline:
            "You're offline. Library, Recent, and Favorites still work."
        case let .transport(message):
            message
        }
    }
}

protocol OpenFoodFactsClientProtocol {

    func search(query: String, pageSize: Int) async throws -> OFFSearchResponse
    func product(barcode: String) async throws -> OFFProductResponse
}

struct OpenFoodFactsClient: OpenFoodFactsClientProtocol {

    static let userAgent = "Caloriest/1.0 (hello@caloriest.app)"
    static let productHost = "https://world.openfoodfacts.org"

    static var productFields: String {
        appendingLocalizedNameField(
            to: "code,product_name,product_name_en,brands,nutriments,serving_size,serving_quantity,image_small_url"
        )
    }

    static var searchFields: String {
        appendingLocalizedNameField(
            to: "code,product_name,product_name_en,brands,nutriments,image_small_url"
        )
    }

    static func appendingLocalizedNameField(to baseFields: String) -> String {
        guard let localizedKey = OFFProduct.localizedProductNameKey else { return baseFields }
        if localizedKey == "product_name_en" { return baseFields }
        return "\(baseFields),\(localizedKey)"
    }

    nonisolated static let logger = Logger(subsystem: "com.caloriest.app", category: "Networking.OFF")

    private let session: Session
    private let throttle: SearchThrottle

    nonisolated init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.waitsForConnectivity = true

        let session = Session(
            configuration: config,
            interceptor: OFFInterceptor(),
            eventMonitors: [OFFEventMonitor()]
        )
        self.init(session: session, throttle: SearchThrottle(limit: 10, window: 60))
    }

    nonisolated init(session: Session, throttle: SearchThrottle) {
        self.session = session
        self.throttle = throttle
    }

    func product(barcode: String) async throws -> OFFProductResponse {
        let url = "\(Self.productHost)/api/v2/product/\(barcode).json"
        let params: [String: String] = ["fields": Self.productFields]
        let decoded: OFFProductResponse
        do {
            let decoder = JSONDecoder()
            decoded = try await session.request(url, parameters: params)
                .validate(statusCode: 200..<300)
                .serializingDecodable(OFFProductResponse.self, decoder: decoder)
                .value
        } catch {
            if Self.isHTTPNotFound(error) {
                throw OFFError.notFound(barcode: barcode)
            }
            throw Self.map(error)
        }
        guard decoded.status == 1, decoded.product != nil else {
            throw OFFError.notFound(barcode: barcode)
        }
        return decoded
    }

    private static func isHTTPNotFound(_ error: Error) -> Bool {
        guard let af = error as? AFError else { return false }
        guard case let .responseValidationFailed(reason: reason) = af else { return false }
        guard case let .unacceptableStatusCode(code: code) = reason else { return false }
        return code == 404
    }

    func search(query: String, pageSize: Int = 20) async throws -> OFFSearchResponse {
        if UITestEnvironment.isRunningUITests && UITestEnvironment.shouldMockOffSearchResults {
            return UITestEnvironment.offSearchFixture
        }
        guard await throttle.reserve() else { throw OFFError.rateLimited }

        let url = "\(Self.productHost)/cgi/search.pl"
        let params: [String: String] = [
            "search_terms": query,
            "search_simple": "1",
            "action": "process",
            "json": "1",
            "page_size": String(pageSize),
            "fields": Self.searchFields
        ]
        do {
            let decoder = JSONDecoder()
            return try await session.request(url, parameters: params)
                .validate(statusCode: 200..<300)
                .serializingDecodable(OFFSearchResponse.self, decoder: decoder)
                .value
        } catch {
            throw Self.map(error)
        }
    }

    private static func map(_ error: Error) -> Error {
        if let af = error as? AFError {
            switch af {
            case let .responseValidationFailed(reason: reason):
                if case let .unacceptableStatusCode(code: code) = reason, code == 429 || code == 503 {
                    return OFFError.rateLimited
                }
                return OFFError.transport(message: af.localizedDescription)
            case let .sessionTaskFailed(error: underlying):
                let urlError = underlying as? URLError
                let offlineCodes: [URLError.Code] = [.notConnectedToInternet, .timedOut, .networkConnectionLost]
                if let urlError, offlineCodes.contains(urlError.code) {
                    return OFFError.offline
                }
                return OFFError.transport(message: underlying.localizedDescription)
            default:
                return OFFError.transport(message: af.localizedDescription)
            }
        }
        return OFFError.transport(message: error.localizedDescription)
    }
}

struct OFFInterceptor: RequestInterceptor {

    func adapt(
        _ urlRequest: URLRequest,
        for session: Session,
        completion: @escaping @Sendable (Result<URLRequest, Error>) -> Void
    ) {
        var req = urlRequest
        req.setValue(OpenFoodFactsClient.userAgent, forHTTPHeaderField: "User-Agent")
        completion(.success(req))
    }
}

final class OFFEventMonitor: EventMonitor {

    let queue = DispatchQueue(label: "com.caloriest.off-event-monitor")

    func requestDidResume(_ request: Request) {
        let method = request.request?.httpMethod ?? "GET"
        let url = request.request?.url?.absoluteString ?? "—"
        OpenFoodFactsClient.logger.info("[OFF] → \(method, privacy: .public) \(url, privacy: .public)")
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
            OpenFoodFactsClient.logger.info("[OFF] ← \(code, privacy: .public) \(url, privacy: .public) \(ms, privacy: .public)ms")
        case let .failure(error):
            OpenFoodFactsClient.logger.error("[OFF] × \(url, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}
