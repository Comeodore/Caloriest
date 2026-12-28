import Foundation
import GRDB

nonisolated struct RowBefore: Codable, Equatable, Sendable {
    let table: SyncedTable
    let key: String
    let row: WireObject?
}

nonisolated enum LocalRows {

    static func find<R: SyncedRow>(_ key: R.Key, in db: Database) throws -> R? {
        try R.read(key, in: db).first
    }

    static func find(_ table: SyncedTable, _ key: String, in db: Database) throws -> WireObject? {
        try wire(table.row, key, in: db)
    }

    static func key(of row: WireObject, in table: SyncedTable) throws -> String {
        try wireKey(table.row, of: row)
    }

    static func write(_ change: Change, in db: Database) throws -> [RowBefore] {
        var before: [RowBefore] = []
        func put(_ table: SyncedTable, _ key: String, _ row: (WireObject?) -> WireObject?) throws {
            let old = try find(table, key, in: db)
            before.append(RowBefore(table: table, key: key, row: old))
            try replace(table.row, key, with: row(old), in: db)
        }
        for table in SyncedTable.deleteOrder {
            for key in change.deletes[table] ?? [] {
                try put(table, key) { _ in nil }
            }
        }
        for table in SyncedTable.writeOrder {
            for patch in change.updates[table] ?? [] {
                try put(table, key(of: patch, in: table)) { $0?.merging(patch) { $1 } }
            }
        }
        for table in SyncedTable.writeOrder {
            for row in change.inserts[table] ?? [] {
                try put(table, key(of: row, in: table)) { _ in row }
            }
        }
        return before
    }

    static func undo(_ before: [RowBefore], in db: Database) throws {
        for change in before.reversed() {
            try replace(change.table.row, change.key, with: change.row, in: db)
        }
    }

    private static func wire<R: SyncedRow>(_: R.Type, _ key: String, in db: Database) throws -> WireObject? {
        try (find(rowKey(R.self, key), in: db) as R?)?.wire()
    }

    private static func wireKey<R: SyncedRow>(_: R.Type, of row: WireObject) throws -> String {
        try R.key(of: row).wire
    }

    private static func rowKey<R: SyncedRow>(_: R.Type, _ text: String) throws -> R.Key {
        guard let key = R.Key(wire: text) else { throw StoreError.unreadableRow(R.table) }
        return key
    }

    private static func replace<R: SyncedRow>(_: R.Type, _ text: String, with row: WireObject?, in db: Database) throws {
        let key = try rowKey(R.self, text)
        let old: R? = try find(key, in: db)
        switch try (old, row.map(R.init(wire:))) {
        case let (old?, new?): try old.update(to: new, in: db)
        case let (nil, new?): try new.insert(in: db)
        case (_?, nil): try R.delete(key, in: db)
        case (nil, nil): break
        }
    }
}

nonisolated extension LocalRows {

    static func replaceAll(with fresh: Dataset, in db: Database) throws {
        let entries = try Difference(to: fresh.diaryEntries, in: db)
        let recipes = try Difference(to: fresh.recipes, in: db)
        let foods = try Difference(to: fresh.foods, in: db)
        let weights = try Difference(to: fresh.weights, in: db)
        let measurements = try Difference(to: fresh.measurements, in: db)
        let targets = try Difference(to: fresh.dailyTargets, in: db)
        let profiles = try Difference(to: fresh.profiles, in: db)

        try entries.delete(in: db)
        try recipes.delete(in: db)
        try foods.delete(in: db)
        try weights.delete(in: db)
        try measurements.delete(in: db)
        try targets.delete(in: db)
        try profiles.delete(in: db)

        try freeLibraryKeys(of: foods.changed, in: db)
        try foods.write(in: db)
        try recipes.write(in: db)
        try profiles.write(in: db)
        try targets.write(in: db)
        try weights.write(in: db)
        try measurements.write(in: db)
        try entries.write(in: db)
    }

    private struct Difference<R: SyncedRow> {

        private let gone: [R.Key]
        let changed: [(old: R, new: R)]
        private let added: [R]

        init(to fresh: [R], in db: Database) throws {
            var stale = try Dictionary(uniqueKeysWithValues: R.read(nil, in: db).map { ($0.key, $0) })
            var changed: [(old: R, new: R)] = []
            var added: [R] = []
            for row in fresh {
                guard let old = stale.removeValue(forKey: row.key) else {
                    added.append(row)
                    continue
                }
                if old != row { changed.append((old, row)) }
            }
            gone = Array(stale.keys)
            self.changed = changed
            self.added = added
        }

        func delete(in db: Database) throws {
            for key in gone {
                try R.delete(key, in: db)
            }
        }

        func write(in db: Database) throws {
            for (old, new) in changed {
                try old.update(to: new, in: db)
            }
            for row in added {
                try row.insert(in: db)
            }
        }
    }

    private static func freeLibraryKeys(of changed: [(old: Food, new: Food)], in db: Database) throws {
        for (old, new) in changed where old.inLibrary {
            var freed = old
            freed.inLibrary = new.inLibrary
            if old.barcode != new.barcode { freed.barcode = nil }
            if old.catalogSlug != new.catalogSlug { freed.catalogSlug = nil }
            try old.update(to: freed, in: db)
        }
    }
}
