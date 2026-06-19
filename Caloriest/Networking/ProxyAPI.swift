@preconcurrency import Alamofire
import Foundation
import OSLog

enum ProxyAPI {

    nonisolated static let logger: Logger = .caloriest(.networkingProxy)
    nonisolated static let baseURL = "https://caloriest-api.comeodore.services"

    nonisolated(unsafe) static let session: Session = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.waitsForConnectivity = true
        return Session(configuration: config, eventMonitors: [ProxyEventMonitor()])
    }()

    static func prewarm() async {
        logger.info("[Proxy] prewarm /healthz start")
        let response = await session.request("\(baseURL)/healthz")
            .validate(statusCode: 200..<300)
            .serializingData()
            .response
        switch response.result {
        case .success:
            let ms = Int((response.metrics?.taskInterval.duration ?? 0) * 1000)
            logger.info("[Proxy] prewarm ok \(ms, privacy: .public)ms")
        case let .failure(error):
            logger.debug("[Proxy] prewarm failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}

final class ProxyEventMonitor: EventMonitor {

    let queue = DispatchQueue(label: "com.caloriest.proxy-event-monitor")

    func requestDidResume(_ request: Request) {
        let method = request.request?.httpMethod ?? "GET"
        let url = request.request?.url?.absoluteString ?? "—"
        ProxyAPI.logger.info("[Proxy] → \(method, privacy: .public) \(url, privacy: .public)")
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
            ProxyAPI.logger
                .info("[Proxy] ← \(code, privacy: .public) \(url, privacy: .public) \(ms, privacy: .public)ms")
        case let .failure(error):
            ProxyAPI.logger.error("[Proxy] × \(url, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}
