import Foundation
import GRDB

nonisolated struct ChangeBuilder {

    let db: Database
    let now: Instant
    private(set) var change = Change()
    private var ids: OrderedIDs

    init(db: Database, now: Instant) {
        self.db = db
        self.now = now
        ids = OrderedIDs(at: now)
    }

    mutating func newID() -> UUID {
        ids.next()
    }

    func existing<R: SyncedRow>(_: R.Type, _ key: R.Key) throws -> R {
        guard let row: R = try LocalRows.find(key, in: db) else { throw StoreError.missingRow(R.table) }
        return row
    }

    mutating func save<R: SyncedRow>(_ row: R) throws {
        let row = row.rounded()
        let old: R? = try LocalRows.find(row.key, in: db)
        guard old != row else { return }
        guard let old, !R.isSentWhole else {
            try change.inserts[R.table, default: []].append(row.wire())
            return
        }
        try change.updates[R.table, default: []].append(Self.patch(from: old, to: row))
    }

    mutating func delete<R: SyncedRow>(_: R.Type, _ key: R.Key) {
        change.deletes[R.table, default: []].append(key.wire)
    }

    private static func patch<R: SyncedRow>(from old: R, to new: R) throws -> WireObject {
        let before = try old.wire()
        let after = try new.wire()
        var columns = Set(after.keys.filter { before[$0] != after[$0] })
        for group in R.fieldsSentTogether where !group.isDisjoint(with: columns) {
            columns.formUnion(group)
        }
        columns.insert(R.keyColumn)
        return after.filter { columns.contains($0.key) }
    }
}

nonisolated extension Store {

    @discardableResult
    func perform<Value: Sendable>(
        _ subject: ChangeSubject,
        _ action: @escaping @Sendable (inout ChangeBuilder) throws -> Value
    ) async throws -> Value {
        let now = Instant(now())
        return try await database.write { db in
            var builder = ChangeBuilder(db: db, now: now)
            let value = try action(&builder)
            let (change, losesSomething) = try ChangeFit.fit(builder.change, reviving: nil, in: db)
            guard !losesSomething else { throw StoreError.brokenReference }
            guard !change.isEmpty else { return value }
            let before = try LocalRows.write(change, in: db)
            try PendingChange(id: builder.newID(), subject: subject, change: change, before: before).append(in: db)
            return value
        }
    }
}
