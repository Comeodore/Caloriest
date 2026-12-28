import CryptoKit
import Foundation
import GRDB

nonisolated extension Store {

    func nextStep() async throws -> (state: SyncState?, head: PendingChange?) {
        try await database.read { db in
            try (SyncState.current(in: db), PendingChange.first(in: db))
        }
    }

    func accept(_ id: UUID, at revision: Int) async throws {
        try await database.write { db in
            try PendingChange.remove(id, in: db)
            try SyncState.know(revision, in: db)
        }
    }

    func takeOut(_ id: UUID, revivingRemovedRows: Bool) async throws -> [ChangeSubject] {
        try await database.write { db in
            try replay(over: nil, revives: revivingRemovedRows, in: db) { $0.id == id ? nil : $0 }
        }
    }

    func replaceQueue(over copy: ServerCopy) async throws -> [ChangeSubject] {
        try await database.write { db in
            try replay(over: copy, revives: true, in: db) { $0 }
        }
    }

    func forgetPhoto(of refused: PendingChange) async throws -> [ChangeSubject] {
        try await database.write { db in
            try replay(over: nil, revives: false, in: db) { $0.id == refused.id ? $0.withoutPhoto() : $0 }
        }
    }

    func rowsWithoutQueue() async throws -> Dataset {
        try await database.write { db in
            var rows = Dataset()
            try db.inSavepoint {
                try Self.undo(PendingChange.all(in: db), in: db)
                rows = try Dataset(from: db)
                return .rollback
            }
            return rows
        }
    }

    private static func undo(_ queue: [PendingChange], in db: Database) throws {
        for pending in queue.reversed() {
            try LocalRows.undo(pending.before, in: db)
        }
    }

    private func replay(
        over copy: ServerCopy?,
        revives: Bool,
        in db: Database,
        keeping wanted: (PendingChange) -> PendingChange?
    ) throws -> [ChangeSubject] {
        let queue = try PendingChange.all(in: db)
        try Self.undo(queue, in: db)
        let known = try revives && !queue.isEmpty ? KnownRows(onTheServerIn: db, andInsertedBy: queue) : nil
        var moving = try copy != nil && SyncState.current(in: db)?.isMoving == true ? MovingQueue() : nil
        if let copy {
            try LocalRows.replaceAll(with: copy.data, in: db)
            try SyncState.take(copy, in: db)
        }
        var undone: [ChangeSubject] = []
        for old in queue {
            guard let new = wanted(old) else {
                try PendingChange.remove(old.id, in: db)
                continue
            }
            let allowed = try moving?.beside(new.change, in: db) ?? new.change
            let (change, losesSomething) = try ChangeFit.fit(allowed, reviving: known, in: db)
            if losesSomething { undone.append(old.subject) }
            guard !change.isEmpty else {
                try PendingChange.remove(old.id, in: db)
                continue
            }
            let before = try LocalRows.write(change, in: db)
            try PendingChange(id: new.id, subject: new.subject, change: change, before: before).replace(old.id, in: db)
        }
        return undone
    }
}

public nonisolated extension Store {

    func localUser(of appleSub: String) async throws -> LocalUser? {
        try await database.read { db in
            guard let state = try SyncState.current(in: db), state.appleSub == appleSub else { return nil }
            return LocalUser(id: state.userId)
        }
    }

    func use(_ session: Session, appleSub: String) async throws -> SignInOutcome {
        try await database.write { db in
            if let state = try SyncState.current(in: db) {
                if state.userId == session.userId { return .ready }
                if session.localCopy == .move {
                    try SyncState.move(to: session.userId, in: db)
                    return .ready
                }
                if session.localCopy == .keep { return .copyIsKept }
                if try PendingChange.first(in: db) != nil { return .unsentChangesOfAnotherAccount }
            }
            try eraseRows(in: db)
            try SyncState.start(userId: session.userId, appleSub: appleSub, in: db)
            return .ready
        }
    }

    func eraseCopy() async throws {
        try await database.write { try eraseRows(in: $0) }
    }

    func startWithoutServer(as userId: UUID) async throws {
        try await database.write { db in
            try eraseRows(in: db)
            try SyncState.start(userId: userId, appleSub: "", in: db)
            try db.execute(sql: "UPDATE syncState SET epoch = 'local', knownRevision = 0")
        }
    }

    func receiveWithoutServer(_ id: UUID, from authorName: String?) async throws {
        try await database.write { db in
            try db.execute(sql: "UPDATE recipes SET isReceived = 1, authorName = ? WHERE id = ?", arguments: [authorName, id])
            try db.execute(sql: """
            UPDATE foods SET lastUsedInRecipeAt = NULL WHERE id IN (SELECT foodId FROM recipeIngredients WHERE recipeId = ?)
            """, arguments: [id])
        }
    }

    private func eraseRows(in db: Database) throws {
        for table in ["pendingChanges", "syncState", "diaryEntries", "recipeIngredients", "recipes", "foods", "weights",
                      "measurements", "dailyTargets", "profiles"] {
            try db.execute(sql: "DELETE FROM \(table)")
        }
    }
}

private nonisolated extension PendingChange {

    func withoutPhoto() -> PendingChange {
        var change = change
        change.inserts[.recipes] = change.inserts[.recipes]?.map(Self.withoutPhoto)
        change.updates[.recipes] = change.updates[.recipes]?.map(Self.withoutPhoto)
        return PendingChange(id: id.derived(for: "without its photo"), subject: subject, change: change, before: before)
    }

    private static func withoutPhoto(_ recipe: WireObject) -> WireObject {
        guard recipe["photoId"] != nil else { return recipe }
        return recipe.merging(["photoId": .null]) { $1 }
    }
}

nonisolated extension UUID {

    func derived(for purpose: String) -> UUID {
        var bytes = withUnsafeBytes(of: uuid) { Array(Insecure.SHA1.hash(data: Data($0) + Data(purpose.utf8)).prefix(16)) }
        bytes[6] = bytes[6] & 0x0F | 0x50
        bytes[8] = bytes[8] & 0x3F | 0x80
        return bytes.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
    }
}
