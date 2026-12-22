@preconcurrency import Alamofire
import Foundation
@testable import Caloriest

final class URLProtocolStub: URLProtocol {

    typealias Handler = @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)

    nonisolated(unsafe) static var requestHandler: Handler?
    nonisolated(unsafe) static var capturedRequests: [URLRequest] = []
    nonisolated(unsafe) static var neverAnswers = false
    static let lock = NSLock()

    static func reset() {
        lock.lock()
        defer { lock.unlock() }
        requestHandler = nil
        capturedRequests = []
        neverAnswers = false
    }

    static func neverAnswer() {
        lock.lock()
        defer { lock.unlock() }
        neverAnswers = true
    }

    static func setHandler(_ handler: @escaping Handler) {
        lock.lock()
        defer { lock.unlock() }
        requestHandler = handler
    }

    static func captured() -> [URLRequest] {
        lock.lock()
        defer { lock.unlock() }
        return capturedRequests
    }

    override static func canInit(with request: URLRequest) -> Bool {
        true
    }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.lock.lock()
        Self.capturedRequests.append(request)
        let handler = Self.requestHandler
        let neverAnswers = Self.neverAnswers
        Self.lock.unlock()
        guard !neverAnswers else { return }
        guard let handler else {
            client?.urlProtocol(
                self,
                didFailWithError: NSError(domain: "URLProtocolStub", code: -1)
            )
            return
        }
        do {
            let (response, body) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

extension URLProtocolStub {

    static func makeStubbedSession(
        refreshToken: @escaping @Sendable () async throws -> String? = { nil }
    ) -> Session {
        ProxyAPI.makeSession(protocolClasses: [URLProtocolStub.self], refreshToken: refreshToken)
    }

    static func respond(_ statusCode: Int = 200, json: String, headers: [String: String] = [:]) {
        setHandler { request in
            guard let url = request.url else { throw URLError(.badURL) }
            return (makeResponse(statusCode: statusCode, url: url, headers: headers), Data(json.utf8))
        }
    }

    static func makeResponse(statusCode: Int, url: URL, headers: [String: String] = [:]) -> HTTPURLResponse {
        guard let response = HTTPURLResponse(
            url: url,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"].merging(headers) { _, new in new }
        ) else {
            fatalError("URLProtocolStub.makeResponse: failed to build HTTPURLResponse for \(url) status=\(statusCode)")
        }
        return response
    }
}
