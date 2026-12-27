import Foundation
import GRDB

nonisolated struct KnownRows {

    private let foods: [String: Food]
    private let recipes: [String: Recipe]
    private var insertedByQueue: [ChangeFit.Reference: WireObject] = [:]

    init(onTheServerIn db: Database, andInsertedBy queue: [PendingChange]) throws {
        foods = try Dictionary(uniqueKeysWithValues: Food.read(nil, in: db).map { ($0.id.wire, $0) })
        recipes = try Dictionary(uniqueKeysWithValues: Recipe.read(nil, in: db).map { ($0.id.wire, $0) })
        for pending in queue {
            for table in [SyncedTable.foods, .recipes] {
                for row in pending.change.inserts[table] ?? [] {
                    let reference = try ChangeFit.Reference(table: table, key: LocalRows.key(of: row, in: table))
                    if insertedByQueue[reference] == nil { insertedByQueue[reference] = row }
                }
            }
        }
    }

    func row(_ reference: ChangeFit.Reference) throws -> WireObject? {
        let known = switch reference.table {
        case .foods: try foods[reference.key]?.wire()
        case .recipes: try recipes[reference.key]?.wire()
        default: nil as WireObject?
        }
        return known ?? insertedByQueue[reference]
    }
}

nonisolated struct ChangeFit {

    struct Reference: Hashable {
        let table: SyncedTable
        let key: String
    }

    private let db: Database
    private let wanted: Change
    private let known: KnownRows?
    private var fit = Change()
    private var losesSomething = false

    static func fit(
        _ change: Change,
        reviving known: KnownRows?,
        in db: Database
    ) throws -> (change: Change, losesSomething: Bool) {
        var work = ChangeFit(db: db, wanted: change, known: known)
        try work.fitDeletes()
        try work.fitUpdates()
        try work.fitInserts()
        return (work.fit, work.losesSomething)
    }

    private mutating func fitDeletes() throws {
        for table in SyncedTable.deleteOrder {
            for key in wanted.deletes[table] ?? [] {
                guard let row = try LocalRows.find(table, key, in: db) else { continue }
                if try !isUsed(Reference(table: table, key: key)) {
                    fit.deletes[table, default: []].append(key)
                } else if row["inLibrary"] == .bool(true) {
                    fit.updates[table, default: []].append(["id": .text(key), "inLibrary": .bool(false)])
                }
            }
        }
    }

    private mutating func fitUpdates() throws {
        for table in SyncedTable.writeOrder {
            for var patch in wanted.updates[table] ?? [] {
                guard let row = try LocalRows.find(table, LocalRows.key(of: patch, in: table), in: db),
                      try hasReferences(patch, in: table) else {
                    losesSomething = losesSomething || Self.isVisible(patch)
                    continue
                }
                if table == .foods, try collides(row.merging(patch) { $1 }) {
                    patch["inLibrary"] = .bool(false)
                }
                fit.updates[table, default: []].append(patch)
            }
        }
        if let foods = fit.updates[.foods] {
            fit.updates[.foods] = foods.filter(Self.isHiding) + foods.filter { !Self.isHiding($0) }
        }
    }

    private mutating func fitInserts() throws {
        for table in SyncedTable.writeOrder {
            for var row in wanted.inserts[table] ?? [] {
                let key = try LocalRows.key(of: row, in: table)
                if !table.isReplacedByInsert, try LocalRows.find(table, key, in: db) != nil { continue }
                guard try hasReferences(row, in: table) else {
                    losesSomething = true
                    continue
                }
                if table == .foods, try collides(row) {
                    row["inLibrary"] = .bool(false)
                }
                fit.inserts[table, default: []].append(row)
            }
        }
    }

    private func isUsed(_ item: Reference) throws -> Bool {
        guard item.table == .foods || item.table == .recipes, let id = UUID(wire: item.key) else { return false }
        let column = item.table == .foods ? "foodId" : "recipeId"
        let entries = try UUID.fetchAll(db, sql: "SELECT id FROM diaryEntries WHERE \(column) = ?", arguments: [id])
        if entries.contains(where: { !isDeleted($0, from: .diaryEntries) }) { return true }
        if item.table == .foods {
            let newLists = Set((wanted.updates[.recipes] ?? []).filter { $0["ingredients"] != nil }.compactMap { $0["id"]?.text })
            let recipes = try UUID.fetchAll(db, sql: "SELECT recipeId FROM recipeIngredients WHERE foodId = ?", arguments: [id])
            if recipes.contains(where: { !newLists.contains($0.wire) && !isDeleted($0, from: .recipes) }) { return true }
        }
        return [SyncedTable.recipes, .diaryEntries].contains { table in
            ((wanted.updates[table] ?? []) + (wanted.inserts[table] ?? [])).contains {
                Self.references(of: $0, in: table).contains(item)
            }
        }
    }

    private func isDeleted(_ id: UUID, from table: SyncedTable) -> Bool {
        fit.deletes[table]?.contains(id.wire) ?? false
    }

    private mutating func hasReferences(_ row: WireObject, in table: SyncedTable) throws -> Bool {
        var revived: [(reference: Reference, row: WireObject)] = []
        for reference in Self.references(of: row, in: table) {
            if try LocalRows.find(reference.table, reference.key, in: db) != nil
                || Self.contains(fit.inserts[reference.table], reference.key) { continue }
            var needed = wanted.inserts[reference.table]?.first { $0["id"]?.text == reference.key }
            if needed == nil, var old = try known?.row(reference) {
                old["inLibrary"] = .bool(false)
                if reference.table == .recipes { old.merge(["isReceived": .bool(false), "authorName": .null]) { $1 } }
                needed = old
                revived.append((reference, old))
            }
            guard let needed, try hasReferences(needed, in: reference.table) else { return false }
        }
        for (reference, row) in revived where !Self.contains(fit.inserts[reference.table], reference.key) {
            fit.inserts[reference.table, default: []].append(row)
        }
        return true
    }

    private func collides(_ food: WireObject) throws -> Bool {
        guard food["inLibrary"] == .bool(true), let id = food["id"]?.text.flatMap(UUID.init(wire:)) else { return false }
        for column in ["barcode", "catalogSlug"] {
            guard let value = food[column]?.text else { continue }
            let others = try UUID.fetchAll(
                db,
                sql: "SELECT id FROM foods WHERE inLibrary AND \(column) = ? AND id <> ?",
                arguments: [value, id]
            )
            let isTaken = others.contains { !isDeleted($0, from: .foods) && !isLeavingLibrary($0) }
                || (fit.inserts[.foods] ?? []).contains { $0["inLibrary"] == .bool(true) && $0[column]?.text == value }
            if isTaken { return true }
        }
        return false
    }

    private func isLeavingLibrary(_ id: UUID) -> Bool {
        (fit.updates[.foods] ?? []).contains { $0["id"]?.text == id.wire && Self.isHiding($0) }
    }

    private static func isVisible(_ patch: WireObject) -> Bool {
        !Set(patch.keys).isSubset(of: ["id", "lastUsedInRecipeAt"])
    }

    private static func isHiding(_ patch: WireObject) -> Bool {
        patch["inLibrary"] == .bool(false)
    }

    private static func contains(_ rows: [WireObject]?, _ key: String) -> Bool {
        rows?.contains { $0["id"]?.text == key } ?? false
    }

    private static func references(of row: WireObject, in table: SyncedTable) -> [Reference] {
        switch table {
        case .recipes:
            (row["ingredients"]?.list ?? []).compactMap { $0["foodId"]?.text }.map { Reference(table: .foods, key: $0) }
        case .diaryEntries:
            [(SyncedTable.foods, row["foodId"]), (.recipes, row["recipeId"])].compactMap { table, value in
                value?.text.map { Reference(table: table, key: $0) }
            }
        default:
            []
        }
    }
}
