@preconcurrency import Alamofire
import Foundation
import OSLog

enum ProxyAPI {

    nonisolated static let logger: Logger = .caloriest(.networkingProxy)
    nonisolated static let productionURL = "https://caloriest-api.comeodore.services"
    nonisolated static let baseURL: String = {
        #if DEBUG
        if let demo = DemoMode.apiBaseURL { return demo }
        #endif
        return productionURL
    }()

    nonisolated static let contractHeaders = ["X-Caloriest-Contract": "2"]

    nonisolated(unsafe) static let session: Session = makeSession()

    nonisolated static func makeSession(
        protocolClasses: [AnyClass]? = nil,
        refreshToken: @escaping @Sendable () async throws -> String? = IDTokenSource.refreshed
    ) -> Session {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 90
        config.waitsForConnectivity = false
        config.httpAdditionalHeaders = contractHeaders
        if let protocolClasses {
            config.protocolClasses = protocolClasses
        }
        return Session(
            configuration: config,
            interceptor: ProxyTokenRefresher(refreshToken: refreshToken),
            eventMonitors: [ProxyEventMonitor()]
        )
    }

    static func prewarm() async {
        _ = await session.request("\(baseURL)/healthz")
            .validate(statusCode: 200..<300)
            .serializingData()
            .response
    }
}

nonisolated enum ProxyRoute {

    static func name(of request: URLRequest?) -> String {
        let path = request?.url?.pathComponents.filter { $0 != "/" } ?? []
        let route = path.first == "v1" ? path.prefix(2) : path.prefix(1)
        return "\(request?.httpMethod ?? "GET") /\(route.joined(separator: "/"))"
    }
}

final class ProxyEventMonitor: EventMonitor {

    let queue = DispatchQueue(label: "com.caloriest.proxy-event-monitor")

    func requestDidResume(_ request: Request) {
        ProxyAPI.logger.info("[Proxy] → \(ProxyRoute.name(of: request.request), privacy: .public)")
    }

    func request(
        _ request: DataRequest,
        didParseResponse response: DataResponse<some Any, AFError>
    ) {
        let route = ProxyRoute.name(of: request.request)
        switch response.result {
        case .success:
            let code = response.response?.statusCode ?? -1
            let ms = Int((response.metrics?.taskInterval.duration ?? 0) * 1000)
            ProxyAPI.logger
                .info("[Proxy] ← \(code, privacy: .public) \(route, privacy: .public) \(ms, privacy: .public)ms")
        case let .failure(error) where error.isCancellation:
            ProxyAPI.logger.info("[Proxy] cancelled \(route, privacy: .public)")
        case let .failure(error):
            let failure = ProxyError(error, response: response.response, data: response.data)
            ProxyAPI.logger.error("[Proxy] × \(route, privacy: .public): \(String(describing: failure), privacy: .public)")
        }
    }
}
