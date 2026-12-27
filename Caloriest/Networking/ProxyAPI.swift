@preconcurrency import Alamofire
import enum CaloriestStore.Contract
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

    nonisolated static let contractHeaders = ["X-Caloriest-Contract": String(Contract.current)]

    nonisolated(unsafe) static let session: Session = makeSession(sessionToken: { LocalData.shared.vault.token })

    nonisolated static func makeSession(
        protocolClasses: [AnyClass]? = nil,
        sessionToken: (@Sendable () -> String?)? = nil,
        onSessionEnd: @escaping @Sendable (SessionEnd) -> Void = SessionEvents.report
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
            eventMonitors: [ProxyEventMonitor(), SessionEndMonitor(sessionToken: sessionToken, onSessionEnd: onSessionEnd)]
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

final class SessionEndMonitor: EventMonitor {
    let queue = DispatchQueue(label: "com.caloriest.session-end-monitor")
    private let sessionToken: (@Sendable () -> String?)?
    private let onSessionEnd: @Sendable (SessionEnd) -> Void

    nonisolated init(
        sessionToken: (@Sendable () -> String?)?,
        onSessionEnd: @escaping @Sendable (SessionEnd) -> Void
    ) {
        self.sessionToken = sessionToken
        self.onSessionEnd = onSessionEnd
    }

    private func isOfThisSession(_ authorization: String) -> Bool {
        guard let sessionToken else { return true }
        return sessionToken().map { authorization == "Bearer \($0)" } ?? false
    }

    func request(
        _ request: DataRequest,
        didParseResponse response: DataResponse<some Any, AFError>
    ) {
        guard let authorization = request.request?.headers["Authorization"], isOfThisSession(authorization),
              let end = SessionEvents.end(status: response.response?.statusCode, body: response.data) else { return }
        ProxyAPI.logger.notice("[Proxy] the session ended on \(ProxyRoute.name(of: request.request), privacy: .public)")
        onSessionEnd(end)
    }
}
