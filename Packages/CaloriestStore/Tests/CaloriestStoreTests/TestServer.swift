@testable import CaloriestStore
import Foundation
import os
import XCTest

struct RawCopy: Equatable {
    let epoch: String
    let revision: Int
    let data: [SyncedTable: [WireObject]]
}

struct TestAccount: Decodable, Equatable {

    let userId: UUID
    let token: String
    let epoch: String

    var session: Session {
        Session(userId: userId, token: token)
    }
}

protocol TestServer: SyncTransport {

    associatedtype Backup: Sendable

    func backup(token: String) async throws -> Backup
    func restore(_ backup: Backup) async throws

    func reset() async throws -> TestAccount
    func startNewEpoch() async throws -> TestAccount
    func write(_ change: Change) async throws -> Bool
    func signOut(token: String) async throws
    func deleteAccount(token: String) async throws
    func copy(token: String) async throws -> RawCopy
}

extension TestServer where Backup == RawCopy {

    func backup(token: String) async throws -> RawCopy {
        try await copy(token: token)
    }

    func restore(_ backup: RawCopy) async throws {
        _ = try await reset()
        var content = Change()
        content.inserts = backup.data.filter { !$0.value.isEmpty }
        for revision in 0..<backup.revision {
            let isWritten = try await write(revision == 0 ? content : Change())
            XCTAssertTrue(isWritten, "the backup could not be written")
        }
        _ = try await startNewEpoch()
    }
}

struct RealServer: TestServer {

    private struct CopyBody: Decodable {
        let epoch: String
        let revision: Int
        let data: [SyncedTable: [WireObject]]
    }

    static let url = url(in: "CALORIEST_SERVER")

    let url: URL
    let transport: HTTPTransport
    private let contract: Int

    init(url: URL, contract: Int = Contract.current) {
        self.url = url
        self.contract = contract
        transport = HTTPTransport(server: url, contract: contract)
    }

    static func fromEnvironment(_ name: String = "CALORIEST_SERVER", contract: Int = Contract.current) throws -> RealServer {
        guard let url = url(in: name) else { throw XCTSkip("\(name) is not set") }
        return RealServer(url: url, contract: contract)
    }

    private static func url(in name: String) -> URL? {
        ProcessInfo.processInfo.environment[name].flatMap(URL.init(string:))
    }

    func answer(to request: SyncRequest, token: String) async -> SyncAnswer {
        await transport.answer(to: request, token: token)
    }

    func reset() async throws -> TestAccount {
        try await JSONDecoder().decode(TestAccount.self, from: call("POST", "test/reset").body)
    }

    func startNewEpoch() async throws -> TestAccount {
        try await JSONDecoder().decode(TestAccount.self, from: call("POST", "test/new-epoch").body)
    }

    func write(_ change: Change) async throws -> Bool {
        try await call("POST", "test/write", body: JSONEncoder().encode(change)).status == 200
    }

    func signOut(token: String) async throws {
        _ = try await call("DELETE", "v1/session", token: token)
    }

    func deleteAccount(token: String) async throws {
        _ = try await call("DELETE", "v1/account", token: token)
    }

    func copy(token: String) async throws -> RawCopy {
        let answer = try await JSONDecoder().decode(CopyBody.self, from: call("GET", "v1/data", token: token).body)
        return RawCopy(epoch: answer.epoch, revision: answer.revision, data: answer.data.sortedByKey())
    }

    func post(_ path: String, _ body: Data, token: String) async throws -> (status: Int, body: Data) {
        try await call("POST", path, token: token, body: body)
    }

    func call(_ method: String, _ path: String, token: String? = nil, body: Data? = nil) async throws -> (status: Int, body: Data) {
        var request = URLRequest(url: url.appending(path: path))
        request.httpMethod = method
        request.httpBody = body
        request.setValue(String(contract), forHTTPHeaderField: "X-Caloriest-Contract")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
    }
}

actor Turnstile {

    private var last: Task<Void, Never>?

    func pass<Value: Sendable>(_ work: @escaping @Sendable () async throws -> Value) async throws -> Value {
        let previous = last
        let turn = Task {
            await previous?.value
            return try await work()
        }
        last = Task { _ = await turn.result }
        return try await turn.value
    }
}

struct MirroredServer: TestServer {

    let real: RealServer
    let fake: FakeServer
    private let turnstile = Turnstile()

    init(real: RealServer, fake: FakeServer) {
        self.real = real
        self.fake = fake
    }

    func answer(to request: SyncRequest, token: String) async -> SyncAnswer {
        let answers = try? await turnstile.pass { [real, fake] in
            await (real.answer(to: request, token: token), fake.answer(to: request, token: token))
        }
        guard let (answer, imitation) = answers else { return .unavailable }
        XCTAssertEqual(Self.comparable(answer), Self.comparable(imitation), "the fake answers another way to \(request)")
        return answer
    }

    func reset() async throws -> TestAccount {
        try await turnstile.pass { [real, fake] in
            let account = try await real.reset()
            await fake.reset(epoch: account.epoch)
            return account
        }
    }

    func startNewEpoch() async throws -> TestAccount {
        try await turnstile.pass { [real, fake] in
            let account = try await real.startNewEpoch()
            await fake.startNewEpoch(named: account.epoch)
            return account
        }
    }

    func write(_ change: Change) async throws -> Bool {
        let (isWritten, isImitated) = try await turnstile.pass { [real, fake] in
            try await (real.write(change), fake.write(change))
        }
        XCTAssertEqual(isWritten, isImitated, "the fake writes another way: \(change)")
        return isWritten
    }

    func signOut(token: String) async throws {
        try await turnstile.pass { [real, fake] in
            try await real.signOut(token: token)
            await fake.signOut(token: token)
        }
    }

    func deleteAccount(token: String) async throws {
        try await turnstile.pass { [real, fake] in
            try await real.deleteAccount(token: token)
            await fake.deleteAccount(token: token)
        }
    }

    func copy(token: String) async throws -> RawCopy {
        let (copy, imitation) = try await turnstile.pass { [real, fake] in
            try await (real.copy(token: token), fake.copy(token: token))
        }
        XCTAssertEqual(copy, imitation, "the fake holds other rows")
        return copy
    }

    private static func comparable(_ answer: SyncAnswer) -> SyncAnswer {
        switch answer {
        case .refused: return .refused(reason: "")
        case let .copy(copy):
            return .copy(ServerCopy(epoch: copy.epoch, revision: copy.revision, lineage: copy.lineage, data: copy.data.sortedByKey()))
        default: return answer
        }
    }
}

final class FaultyTransport: SyncTransport {

    enum Fault: Equatable {
        case requestLost
        case answerLost
        case sentTwice
        case answeredTooLate
    }

    private struct State {
        var faults: [Fault?] = []
        var isOffline = false
        var requests: [SyncRequest] = []
        var applied: Set<String> = []
        var refusals: [String] = []
        var late: [Task<SyncAnswer, Never>] = []
        var beforeAnswer: (@Sendable () async throws -> Void)?
        var afterAnswer: (@Sendable () async throws -> Void)?
    }

    private let server: any SyncTransport
    private let state = OSAllocatedUnfairLock(initialState: State())

    init(_ server: any SyncTransport) {
        self.server = server
    }

    var requests: [SyncRequest] {
        state.withLock { $0.requests }
    }

    var changes: [SentChange] {
        requests.compactMap(SentChange.init)
    }

    var appliedCount: Int {
        state.withLock { $0.applied.count }
    }

    var refusals: [String] {
        state.withLock { $0.refusals }
    }

    func plan(_ faults: Fault?...) {
        state.withLock { $0.faults += faults }
    }

    func goOffline(_ value: Bool) {
        state.withLock { $0.isOffline = value }
    }

    func beforeNextAnswer(_ action: @escaping @Sendable () async throws -> Void) {
        state.withLock { $0.beforeAnswer = action }
    }

    func afterNextAnswer(_ action: @escaping @Sendable () async throws -> Void) {
        state.withLock { $0.afterAnswer = action }
    }

    func calmDown() async {
        let late = state.withLock { state in
            state.faults = []
            defer { state.late = [] }
            return state.late
        }
        for task in late {
            _ = await task.value
        }
    }

    func answer(to request: SyncRequest, token: String) async -> SyncAnswer {
        let (fault, isOffline, before, after) = state.withLock { state in
            state.requests.append(request)
            defer {
                state.beforeAnswer = nil
                state.afterAnswer = nil
            }
            return (state.faults.isEmpty ? nil : state.faults.removeFirst(), state.isOffline, state.beforeAnswer, state.afterAnswer)
        }
        if isOffline || fault == .requestLost { return .unavailable }
        try? await before?()
        if fault == .answeredTooLate {
            let late = Task {
                try? await Task.sleep(for: .milliseconds(4))
                return await self.pass(request, token)
            }
            state.withLock { $0.late.append(late) }
            return .unavailable
        }
        var answer = await pass(request, token)
        if fault == .sentTwice { answer = await pass(request, token) }
        try? await after?()
        return fault == .answerLost ? .unavailable : answer
    }

    private func pass(_ request: SyncRequest, _ token: String) async -> SyncAnswer {
        let answer = await server.answer(to: request, token: token)
        if case .applied = answer, let id = SentChange(request)?.id {
            state.withLock { _ = $0.applied.insert(id) }
        }
        if case let .refused(reason) = answer { state.withLock { $0.refusals.append(reason) } }
        return answer
    }
}

struct SentChange: Decodable, Equatable {

    let id: String
    let epoch: String
    let baseRevision: Int
    let inserts: [SyncedTable: [WireObject]]
    let updates: [SyncedTable: [WireObject]]
    let deletes: [SyncedTable: [String]]

    init?(_ request: SyncRequest) {
        guard case let .change(body) = request, let change = try? JSONDecoder().decode(SentChange.self, from: body) else { return nil }
        self = change
    }
}

extension [SyncedTable: [WireObject]] {

    func sortedByKey() -> Self {
        let keys: [SyncedTable: String] = [.foods: "id", .recipes: "id", .diaryEntries: "id", .weights: "day", .dailyTargets: "firstDay"]
        return Dictionary(uniqueKeysWithValues: SyncedTable.allCases.map { table in
            (table, (self[table] ?? []).sorted { left, right in
                keys[table].map { left[$0]?.text ?? "" < right[$0]?.text ?? "" } ?? false
            })
        })
    }
}

extension Dataset {

    func sortedByKey() -> Dataset {
        var copy = self
        copy.dailyTargets.sort { $0.firstDay < $1.firstDay }
        copy.weights.sort { $0.day < $1.day }
        copy.foods.sort { $0.id.uuidString < $1.id.uuidString }
        copy.recipes.sort { $0.id.uuidString < $1.id.uuidString }
        copy.diaryEntries.sort { $0.id.uuidString < $1.id.uuidString }
        return copy
    }
}
