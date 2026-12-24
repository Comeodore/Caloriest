import Foundation
import GRDB

public nonisolated struct PendingChange: Equatable, Sendable {

    public let id: UUID
    public let subject: ChangeSubject
    public let change: Change
    let before: [RowBefore]
}

nonisolated extension PendingChange: FetchableRecord {

    public init(row: Row) throws {
        id = try row.decode(forColumn: "id")
        subject = try row.decode(forColumn: "subject")
        change = try JSONText.decode(row.decode(forColumn: "change"))
        before = try JSONText.decode(row.decode(forColumn: "before"))
    }

    static func all(in db: Database) throws -> [PendingChange] {
        try fetchAll(db, sql: "SELECT * FROM pendingChanges ORDER BY position")
    }

    static func first(in db: Database) throws -> PendingChange? {
        try fetchOne(db, sql: "SELECT * FROM pendingChanges ORDER BY position LIMIT 1")
    }

    static func count(in db: Database) throws -> Int {
        try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM pendingChanges") ?? 0
    }

    func append(in db: Database) throws {
        try db.execute(
            sql: "INSERT INTO pendingChanges (id, subject, change, before) VALUES (?, ?, ?, ?)",
            arguments: [id, subject, JSONText.encode(change), JSONText.encode(before)]
        )
    }

    func replace(_ oldID: UUID, in db: Database) throws {
        try db.execute(
            sql: "UPDATE pendingChanges SET id = ?, change = ?, before = ? WHERE id = ?",
            arguments: [id, JSONText.encode(change), JSONText.encode(before), oldID]
        )
    }

    static func remove(_ id: UUID, in db: Database) throws {
        try db.execute(sql: "DELETE FROM pendingChanges WHERE id = ?", arguments: [id])
    }
}

extension ChangeSubject: DatabaseValueConvertible {}

nonisolated enum JSONText {

    static func encode(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try String(decoding: encoder.encode(value), as: UTF8.self)
    }

    static func decode<Value: Decodable>(_ text: String) throws -> Value {
        try JSONDecoder().decode(Value.self, from: Data(text.utf8))
    }
}
