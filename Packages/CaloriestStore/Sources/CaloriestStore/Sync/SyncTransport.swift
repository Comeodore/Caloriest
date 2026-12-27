import Foundation

public nonisolated struct ServerCopy: Codable, Equatable, Sendable {

    public let epoch: String
    public let revision: Int
    public let lineage: [String: Int]
    public let data: Dataset
}

public nonisolated enum SyncRequest: Equatable, Sendable {
    case change(Data)
    case download(epoch: String?, knownRevision: Int?)
    case giveBack(Data)
}

public nonisolated enum SyncAnswer: Equatable, Sendable {
    case applied(revision: Int)
    case copy(ServerCopy)
    case unchanged
    case stale
    case epochChanged(epoch: String, restoredFrom: [String: Int])
    case replaceNotAllowed
    case serverBehind
    case refused(reason: String)
    case sessionEnded
    case accountDeleted
    case appTooOld(oldest: Int?)
    case unavailable
}

public nonisolated protocol SyncTransport: Sendable {

    func answer(to request: SyncRequest, token: String) async -> SyncAnswer
}

public nonisolated struct LocalUser: Codable, Equatable, Sendable {

    public let id: UUID

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id.wire, forKey: .id)
    }
}

public nonisolated enum SignInOutcome: Equatable, Sendable {
    case ready
    case copyIsKept
    case unsentChangesOfAnotherAccount
}

public nonisolated struct Session: Codable, Equatable, Sendable {

    public enum LocalCopy: String, Codable, Sendable {
        case keep
        case move
        case erase
    }

    public let userId: UUID
    public let token: String
    public let localCopy: LocalCopy

    public init(userId: UUID, token: String, localCopy: LocalCopy = .erase) {
        self.userId = userId
        self.token = token
        self.localCopy = localCopy
    }

    static func user(in token: String) -> UUID? {
        let parts = token.split(separator: "_", maxSplits: 2)
        guard parts.count == 3, parts[1].count == 32 else { return nil }
        var text = String(parts[1])
        for offset in [20, 16, 12, 8] {
            text.insert("-", at: text.index(text.startIndex, offsetBy: offset))
        }
        return UUID(uuidString: text)
    }
}

nonisolated extension SyncRequest {

    private struct ChangeBody: Encodable {
        let id: String
        let epoch: String
        let baseRevision: Int
        let inserts: [SyncedTable: [WireObject]]
        let updates: [SyncedTable: [WireObject]]
        let deletes: [SyncedTable: [String]]
    }

    private struct CopyBody: Encodable {
        let epoch: String
        let lineage: [String: Int]
        let data: [SyncedTable: [WireObject]]
    }

    static func change(_ pending: PendingChange, epoch: String, baseRevision: Int) throws -> SyncRequest {
        try .change(JSONEncoder().encode(ChangeBody(
            id: pending.id.wire,
            epoch: epoch,
            baseRevision: baseRevision,
            inserts: pending.change.inserts,
            updates: pending.change.updates,
            deletes: pending.change.deletes
        )))
    }

    static func giveBack(_ rows: Dataset, epoch: String, lineage: [String: Int]) throws -> SyncRequest {
        try .giveBack(JSONEncoder().encode(CopyBody(epoch: epoch, lineage: lineage, data: rows.wire())))
    }
}

nonisolated extension SyncAnswer {

    private struct Applied: Decodable {
        let revision: Int
    }

    private struct Refusal: Decodable {
        let code: String
        let reason: String?
        let epoch: String?
        let restoredFrom: [String: Int]?
        let oldest: Int?
    }

    init(status: Int, body: Data, to request: SyncRequest) {
        let decoder = JSONDecoder()
        let refusal = try? decoder.decode(Refusal.self, from: body)
        var answer: SyncAnswer?
        switch (status, refusal?.code) {
        case (200, _):
            if case .change = request {
                answer = (try? decoder.decode(Applied.self, from: body)).map { .applied(revision: $0.revision) }
            } else {
                answer = (try? decoder.decode(ServerCopy.self, from: body)).map { .copy($0) }
            }
        case (204, _): answer = .unchanged
        case (401, _): answer = .sessionEnded
        case (409, "stale"): answer = .stale
        case (409, "epoch_changed"):
            if let epoch = refusal?.epoch, let restoredFrom = refusal?.restoredFrom {
                answer = .epochChanged(epoch: epoch, restoredFrom: restoredFrom)
            }
        case (409, "replace_not_allowed"): answer = .replaceNotAllowed
        case (409, "server_behind"): answer = .serverBehind
        case (410, _): answer = .accountDeleted
        case (413, _), (422, _): answer = .refused(reason: refusal?.reason ?? "too_large")
        case (426, _): answer = .appTooOld(oldest: refusal?.oldest)
        default: break
        }
        self = answer ?? .unavailable
    }
}
