import Foundation
import GRDB

public nonisolated struct SyncState: Equatable, Sendable, FetchableRecord {

    public let userId: UUID
    public let appleSub: String
    public let epoch: String?
    public let knownRevision: Int?
    public let lineage: [String: Int]
    public let isMoving: Bool
    public let isOutdated: Bool

    public init(row: Row) throws {
        userId = try row.decode(forColumn: "userId")
        appleSub = try row.decode(forColumn: "appleSub")
        epoch = try row.decode(forColumn: "epoch")
        knownRevision = try row.decode(forColumn: "knownRevision")
        lineage = try JSONText.decode(row.decode(forColumn: "lineage"))
        isMoving = try row.decode(forColumn: "isMoving")
        isOutdated = try row.decode(forColumn: "isOutdated")
    }

    var wholeLineage: [String: Int] {
        guard let epoch, let knownRevision else { return [:] }
        return lineage.merging([epoch: knownRevision]) { $1 }
    }

    func isAhead(ofRestored states: [String: Int]) -> Bool {
        let mine = wholeLineage
        let grewOutOfIt = states.contains { $0.value == 0 || mine[$0.key] ?? -1 >= $0.value }
        return grewOutOfIt && states.values.contains { knownRevision ?? 0 > $0 }
    }

    static func current(in db: Database) throws -> SyncState? {
        try fetchOne(db, sql: "SELECT * FROM syncState")
    }

    static func start(userId: UUID, appleSub: String, in db: Database) throws {
        try db.execute(sql: "INSERT INTO syncState (userId, appleSub) VALUES (?, ?)", arguments: [userId, appleSub])
    }

    static func move(to userId: UUID, in db: Database) throws {
        try db.execute(
            sql: "UPDATE syncState SET userId = ?, epoch = NULL, knownRevision = NULL, lineage = '{}', isMoving = 1",
            arguments: [userId]
        )
    }

    static func markOutdated(in db: Database) throws {
        try db.execute(sql: "UPDATE syncState SET isOutdated = 1")
    }

    static func know(_ revision: Int, in db: Database) throws {
        try db.execute(sql: "UPDATE syncState SET knownRevision = ?", arguments: [revision])
    }

    static func take(_ copy: ServerCopy, in db: Database) throws {
        try db.execute(
            sql: "UPDATE syncState SET epoch = ?, knownRevision = ?, lineage = ?, isMoving = 0, isOutdated = 0",
            arguments: [copy.epoch, copy.revision, JSONText.encode(copy.lineage)]
        )
    }
}
