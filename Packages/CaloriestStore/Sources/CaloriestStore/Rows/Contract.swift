import GRDB

public nonisolated enum Contract {

    static let first = 2
    static let upgrades = [
        ContractUpgrade(version: 3, added: [
            .init(table: .recipes, name: "isReceived", definition: "INTEGER NOT NULL DEFAULT 0", value: .bool(false)),
            .init(table: .recipes, name: "authorName", definition: "TEXT", value: .null)
        ]),
        ContractUpgrade(version: 4, newTables: ["""
        CREATE TABLE measurements (
            day            TEXT NOT NULL PRIMARY KEY,
            neckCm         REAL,
            shouldersCm    REAL,
            chestCm        REAL,
            waistCm        REAL,
            hipsCm         REAL,
            bicepsLeftCm   REAL,
            bicepsRightCm  REAL,
            forearmLeftCm  REAL,
            forearmRightCm REAL,
            wristLeftCm    REAL,
            wristRightCm   REAL,
            thighLeftCm    REAL,
            thighRightCm   REAL,
            calfLeftCm     REAL,
            calfRightCm    REAL
        ) STRICT
        """], added: [
            .init(table: .profiles, name: "calculatedForKg", definition: "REAL", value: .null)
        ]),
        ContractUpgrade(version: 5, removed: [
            .init(table: .foods, name: "emoji"),
            .init(table: .recipes, name: "emoji")
        ])
    ]

    public static var current: Int {
        upgrades.last?.version ?? first
    }
}

nonisolated struct ContractUpgrade: Sendable {

    struct AddedField: Sendable {
        let table: SyncedTable
        let name: String
        let definition: String
        let value: WireValue
    }

    struct RemovedField: Sendable {
        let table: SyncedTable
        let name: String
    }

    let version: Int
    var newTables: [String] = []
    var added: [AddedField] = []
    var removed: [RemovedField] = []

    func run(in db: Database) throws {
        for table in newTables {
            try db.execute(sql: table)
        }
        for field in added {
            try db.execute(sql: "ALTER TABLE \(field.table.rawValue) ADD COLUMN \(field.name) \(field.definition)")
        }
        for field in removed {
            try db.execute(sql: "ALTER TABLE \(field.table.rawValue) DROP COLUMN \(field.name)")
        }
        for old in try PendingChange.all(in: db) {
            var change = old.change
            for table in SyncedTable.allCases {
                change.inserts[table] = change.inserts[table]?.map { upgraded($0, of: table, isWhole: true) }
                let updates = change.updates[table]?
                    .map { upgraded($0, of: table, isWhole: false) }
                    .filter { !Set($0.keys).isSubset(of: [table.row.keyColumn]) }
                change.updates[table] = updates?.isEmpty == false ? updates : nil
            }
            guard !change.isEmpty else {
                try PendingChange.remove(old.id, in: db)
                continue
            }
            let before = old.before.map { before in
                RowBefore(table: before.table, key: before.key, row: before.row.map { upgraded($0, of: before.table, isWhole: true) })
            }
            try PendingChange(id: old.id, subject: old.subject, change: change, before: before).replace(old.id, in: db)
        }
        try SyncState.markOutdated(in: db)
    }

    private func upgraded(_ row: WireObject, of table: SyncedTable, isWhole: Bool) -> WireObject {
        var new = row
        for field in removed where field.table == table {
            new[field.name] = nil
        }
        let groups = table.row.fieldsSentTogether
        for field in added where field.table == table {
            let belongs = groups.contains { $0.contains(field.name) && !$0.isDisjoint(with: row.keys) }
            if isWhole || belongs { new[field.name] = field.value }
        }
        return new
    }
}
