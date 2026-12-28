import CaloriestStore
import Foundation
import os
@testable import Caloriest

final nonisolated class FakeServer: Sendable {

    struct SentChange: Decodable {
        let baseRevision: Int
        let inserts: [SyncedTable: [WireObject]]
        let updates: [SyncedTable: [WireObject]]
        let deletes: [SyncedTable: [String]]
    }

    private struct Copy: Encodable {
        let epoch: String
        let revision: Int
        let lineage: [String: Int]
        let data: [SyncedTable: [WireObject]]
    }

    private struct State {
        var tables: [SyncedTable: [String: WireObject]] = [:]
        var revision = 0
        var changes: [SentChange] = []
        var isReachable = true
        var refuses: @Sendable (SentChange) -> Bool = { _ in false }
        var shopAnswers: [String: String] = [:]
    }

    private static let keys: [SyncedTable: String] = [
        .dailyTargets: "firstDay", .weights: "day", .measurements: "day", .foods: "id", .recipes: "id", .diaryEntries: "id"
    ]

    private static let refusal = Data(#"{"code":"refused","reason":"content"}"#.utf8)

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let userId = "6f9619ff-8b86-4011-b42d-00c04fc964ff"

    var uid: String {
        userId.uppercased()
    }

    var changes: [SentChange] {
        state.withLock { $0.changes }
    }

    private var token: String {
        "cal_\(userId.replacingOccurrences(of: "-", with: ""))_\(String(repeating: "k", count: 43))"
    }

    func rows(_ table: SyncedTable) -> [WireObject] {
        state.withLock { Array($0.tables[table, default: [:]].values) }
    }

    func isReachable(_ isReachable: Bool) {
        state.withLock { $0.isReachable = isReachable }
    }

    func refuses(_ change: @escaping @Sendable (SentChange) -> Bool) {
        state.withLock { $0.refuses = change }
    }

    func shopAnswers(_ path: String, with json: String) {
        state.withLock { $0.shopAnswers[path] = json }
    }

    @MainActor
    func serve() {
        URLProtocolStub.setHandler { [self] request in
            guard let url = request.url, state.withLock({ $0.isReachable }) else { throw URLError(.notConnectedToInternet) }
            let (status, body) = try answer(to: request, at: url)
            return (URLProtocolStub.makeResponse(statusCode: status, url: url), body)
        }
    }

    private func answer(to request: URLRequest, at url: URL) throws -> (Int, Data) {
        let route = "\(request.httpMethod ?? "") \(url.path())"
        if route == "POST /v1/session" {
            return (200, Data(#"{"userId":"\#(userId)","token":"\#(token)","localCopy":"keep"}"#.utf8))
        }
        guard request.value(forHTTPHeaderField: "Authorization") == "Bearer \(token)" else {
            return (401, Data(#"{"code":"session_ended"}"#.utf8))
        }
        switch route {
        case "GET /v1/data":
            let known = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .first { $0.name == "knownRevision" }?.value.flatMap { Int($0) }
            return try state.withLock { try Self.download(known: known, from: $0) }
        case "POST /v1/changes":
            let change = try JSONDecoder().decode(SentChange.self, from: request.sentBody)
            return state.withLock { Self.apply(change, to: &$0) }
        default:
            guard let json = state.withLock({ $0.shopAnswers[url.path()] }) else { throw URLError(.networkConnectionLost) }
            return (200, Data(json.utf8))
        }
    }

    private static func apply(_ change: SentChange, to state: inout State) -> (Int, Data) {
        guard change.baseRevision == state.revision else { return (409, Data(#"{"code":"stale"}"#.utf8)) }
        guard !state.refuses(change), let tables = written(change, over: state.tables) else { return (422, refusal) }
        state.tables = tables
        state.changes.append(change)
        state.revision += 1
        return (200, Data(#"{"revision":\#(state.revision)}"#.utf8))
    }

    private static func download(known: Int?, from state: State) throws -> (Int, Data) {
        if known == state.revision { return (204, Data()) }
        let copy = Copy(
            epoch: "the-epoch-of-the-fake-server",
            revision: state.revision,
            lineage: [:],
            data: Dictionary(uniqueKeysWithValues: SyncedTable.allCases.map { ($0, Array(state.tables[$0, default: [:]].values)) })
        )
        return try (200, JSONEncoder().encode(copy))
    }

    private static func written(
        _ change: SentChange,
        over tables: [SyncedTable: [String: WireObject]]
    ) -> [SyncedTable: [String: WireObject]]? {
        var next = tables
        for (table, keys) in change.deletes {
            for key in keys {
                next[table]?[key] = nil
            }
        }
        for (table, patches) in change.updates {
            for patch in patches {
                let key = key(of: patch, in: table)
                guard let row = next[table]?[key] else { return nil }
                next[table]?[key] = row.merging(patch) { $1 }
            }
        }
        for (table, rows) in change.inserts {
            for row in rows {
                next[table, default: [:]][key(of: row, in: table)] = row
            }
        }
        return next
    }

    private static func key(of row: WireObject, in table: SyncedTable) -> String {
        guard let column = keys[table], case let .text(key) = row[column] else { return "" }
        return key
    }
}

nonisolated extension URLRequest {

    var sentBody: Data {
        if let httpBody { return httpBody }
        guard let stream = httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var body = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            body.append(buffer, count: count)
        }
        return body
    }
}

nonisolated extension AppleCredential {

    static let ofAnna = AppleCredential(
        identityToken: "apple-identity-token",
        code: "apple-authorization-code",
        nonce: "the-raw-nonce-of-this-sign-in",
        user: "001234.apple-user",
        name: "Anna"
    )
}
