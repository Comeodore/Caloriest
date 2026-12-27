import Foundation
import GRDB

public nonisolated extension SyncedRow {

    static func read(_ key: Key?, in db: Database) throws -> [Self] {
        guard let key else { return try fetchAll(db, sql: "SELECT * FROM \(table.rawValue) ORDER BY \(keyColumn)") }
        return try fetchAll(
            db.cachedStatement(sql: "SELECT * FROM \(table.rawValue) WHERE \(keyColumn) = ?"),
            arguments: [key]
        )
    }

    func insert(in db: Database) throws {
        try StoredFields.insert(databaseDictionary, into: Self.table, in: db)
    }

    func update(to new: Self, in db: Database) throws {
        try StoredFields.update(databaseDictionary, to: new.databaseDictionary, of: Self.self, key, in: db)
    }

    static func delete(_ key: Key, in db: Database) throws {
        try db.cachedStatement(sql: "DELETE FROM \(table.rawValue) WHERE \(keyColumn) = ?").execute(arguments: [key])
    }
}

public nonisolated extension Recipe {

    init(row: Row) throws {
        id = try row.decode(forColumn: "id")
        inLibrary = try row.decode(forColumn: "inLibrary")
        name = try row.decode(forColumn: "name")
        description = try row.decode(forColumn: "description")
        photoId = try row.decode(forColumn: "photoId")
        isLiquid = try row.decode(forColumn: "isLiquid")
        cookedWeightG = try row.decode(forColumn: "cookedWeightG")
        createdAt = try row.decode(forColumn: "createdAt")
        ingredients = []
        isReceived = try row.decode(forColumn: "isReceived")
        authorName = try row.decode(forColumn: "authorName")
    }

    static func read(_ key: UUID?, in db: Database) throws -> [Recipe] {
        let one = key == nil ? "" : "WHERE id = ?"
        let ofOne = key == nil ? "" : "WHERE recipeId = ?"
        let arguments: StatementArguments = key.map { [$0] } ?? []
        var recipes = try fetchAll(db, sql: "SELECT * FROM recipes \(one) ORDER BY id", arguments: arguments)
        let rows = try Row.fetchAll(
            db,
            sql: "SELECT recipeId, id, foodId, grams FROM recipeIngredients \(ofOne) ORDER BY recipeId, position",
            arguments: arguments
        )
        let lists = try Dictionary(grouping: rows) { try $0.decode(UUID.self, forColumn: "recipeId") }
        for index in recipes.indices {
            recipes[index].ingredients = try (lists[recipes[index].id] ?? []).map { row in
                try Ingredient(
                    id: row.decode(forColumn: "id"),
                    foodId: row.decode(forColumn: "foodId"),
                    grams: row.decode(forColumn: "grams")
                )
            }
        }
        return recipes
    }

    func insert(in db: Database) throws {
        try StoredFields.insert(ownFields(), into: .recipes, in: db)
        try insertIngredients(in: db)
    }

    func update(to new: Recipe, in db: Database) throws {
        try StoredFields.update(ownFields(), to: new.ownFields(), of: Recipe.self, id, in: db)
        guard ingredients != new.ingredients else { return }
        try Self.deleteIngredients(of: id, in: db)
        try new.insertIngredients(in: db)
    }

    static func delete(_ key: UUID, in db: Database) throws {
        try deleteIngredients(of: key, in: db)
        try db.execute(sql: "DELETE FROM recipes WHERE id = ?", arguments: [key])
    }

    private func ownFields() throws -> [String: DatabaseValue] {
        try databaseDictionary.filter { $0.key != "ingredients" }
    }

    private func insertIngredients(in db: Database) throws {
        for (position, ingredient) in ingredients.enumerated() {
            try db.cachedStatement(sql: """
            INSERT INTO recipeIngredients (id, recipeId, position, foodId, grams) VALUES (?, ?, ?, ?, ?)
            """).execute(arguments: [ingredient.id, id, position, ingredient.foodId, ingredient.grams])
        }
    }

    private static func deleteIngredients(of id: UUID, in db: Database) throws {
        try db.execute(sql: "DELETE FROM recipeIngredients WHERE recipeId = ?", arguments: [id])
    }
}

private nonisolated enum StoredFields {

    static func insert(_ fields: [String: DatabaseValue], into table: SyncedTable, in db: Database) throws {
        let fields = fields.sorted { $0.key < $1.key }
        let columns = fields.map(\.key).joined(separator: ", ")
        let marks = Array(repeating: "?", count: fields.count).joined(separator: ", ")
        try db.cachedStatement(sql: "INSERT INTO \(table.rawValue) (\(columns)) VALUES (\(marks))")
            .execute(arguments: StatementArguments(fields.map(\.value)))
    }

    static func update<R: SyncedRow>(
        _ old: [String: DatabaseValue],
        to new: [String: DatabaseValue],
        of _: R.Type,
        _ key: R.Key,
        in db: Database
    ) throws {
        let changed = new.filter { old[$0.key] != $0.value }.sorted { $0.key < $1.key }
        guard !changed.isEmpty else { return }
        let assignments = changed.map { "\($0.key) = ?" }.joined(separator: ", ")
        try db.cachedStatement(sql: "UPDATE \(R.table.rawValue) SET \(assignments) WHERE \(R.keyColumn) = ?")
            .execute(arguments: StatementArguments(changed.map(\.value) + [key.databaseValue]))
    }
}
