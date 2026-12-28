import GRDB

nonisolated struct MovingQueue {

    private var broughtByQueue: Set<ChangeFit.Reference> = []

    mutating func beside(_ change: Change, in db: Database) throws -> Change {
        let profile = ChangeFit.Reference(table: .profiles, key: OnlyRow().wire)
        let hasProfile = try !broughtByQueue.contains(profile) && LocalRows.find(.profiles, profile.key, in: db) != nil
        var kept = change
        for table in [SyncedTable.profiles, .dailyTargets, .weights, .measurements] {
            if hasProfile, table == .profiles || table == .dailyTargets {
                kept.inserts[table] = nil
                kept.updates[table] = nil
                kept.deletes[table] = nil
                continue
            }
            for row in change.inserts[table] ?? [] {
                let reference = try reference(to: row, in: table)
                if try LocalRows.find(table, reference.key, in: db) == nil { broughtByQueue.insert(reference) }
            }
            kept.inserts[table] = try own(change.inserts[table], in: table)
            kept.updates[table] = try own(change.updates[table], in: table)
            let deletes = change.deletes[table]?.filter { broughtByQueue.contains(ChangeFit.Reference(table: table, key: $0)) }
            kept.deletes[table] = deletes?.isEmpty == false ? deletes : nil
        }
        return kept
    }

    private func own(_ rows: [WireObject]?, in table: SyncedTable) throws -> [WireObject]? {
        let own = try rows?.filter { try broughtByQueue.contains(reference(to: $0, in: table)) }
        return own?.isEmpty == false ? own : nil
    }

    private func reference(to row: WireObject, in table: SyncedTable) throws -> ChangeFit.Reference {
        try ChangeFit.Reference(table: table, key: LocalRows.key(of: row, in: table))
    }
}
