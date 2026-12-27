import Foundation

public nonisolated struct HTTPTransport: SyncTransport, AccountTransport {

    private struct SignInBody: Encodable {

        private enum CodingKeys: CodingKey {
            case localUser
        }

        let proof: any IdentityProof
        let localUser: LocalUser?

        func encode(to encoder: Encoder) throws {
            try proof.encode(to: encoder)
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(localUser, forKey: .localUser)
        }
    }

    private let server: URL
    private let contract: Int
    private let session: URLSession

    public init(server: URL, timeout: TimeInterval = 30, protocolClasses: [AnyClass]? = nil) {
        self.init(server: server, timeout: timeout, contract: Contract.current, protocolClasses: protocolClasses)
    }

    public init(server: URL, timeout: TimeInterval = 30, contract: Int, protocolClasses: [AnyClass]? = nil) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout * 4
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        if let protocolClasses { configuration.protocolClasses = protocolClasses }
        self.server = server
        self.contract = contract
        session = URLSession(configuration: configuration)
    }

    public func answer(to request: SyncRequest, token: String) async -> SyncAnswer {
        let answer = switch request {
        case let .change(body): await call("POST", "v1/changes", token: token, body: body)
        case let .giveBack(body): await call("POST", "v1/data", token: token, body: body)
        case let .download(epoch, knownRevision):
            await call("GET", "v1/data", query: [
                URLQueryItem(name: "epoch", value: epoch),
                URLQueryItem(name: "knownRevision", value: knownRevision.map(String.init))
            ], token: token)
        }
        return answer.map { SyncAnswer(status: $0.status, body: $0.body, to: request) } ?? .unavailable
    }

    public func signIn(_ proof: any IdentityProof, localUser: LocalUser?) async -> SignInAnswer {
        guard let body = try? JSONEncoder().encode(SignInBody(proof: proof, localUser: localUser)),
              let answer = await call("POST", "v1/session", body: body) else { return .unavailable }
        return AccountAnswer.signIn(status: answer.status, body: answer.body)
    }

    public func confirm(_ proof: any IdentityProof, token: String) async -> ConfirmAnswer {
        guard let body = try? JSONEncoder().encode(proof),
              let answer = await call("POST", "v1/session/confirm", token: token, body: body) else { return .unavailable }
        return AccountAnswer.confirm(status: answer.status, body: answer.body)
    }

    public func deleteAccount(token: String) async -> DeletionAnswer {
        guard let answer = await call("DELETE", "v1/account", token: token) else { return .unavailable }
        return AccountAnswer.deletion(status: answer.status, body: answer.body)
    }

    public func signOut(token: String) async -> Bool {
        guard let answer = await call("DELETE", "v1/session", token: token) else { return false }
        return answer.status == 200 || answer.status == 401
    }

    private func call(
        _ method: String,
        _ path: String,
        query: [URLQueryItem] = [],
        token: String? = nil,
        body: Data? = nil
    ) async -> (status: Int, body: Data)? {
        let asked = query.filter { $0.value != nil }
        let url = server.appending(path: path)
        var request = URLRequest(url: asked.isEmpty ? url : url.appending(queryItems: asked))
        request.httpMethod = method
        request.httpBody = body
        request.setValue(String(contract), forHTTPHeaderField: "X-Caloriest-Contract")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        guard let (data, response) = try? await session.data(for: request), let http = response as? HTTPURLResponse else { return nil }
        return (http.statusCode, data)
    }
}
