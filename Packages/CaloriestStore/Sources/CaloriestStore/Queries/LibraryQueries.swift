import Foundation
import GRDB

public nonisolated struct LibraryProduct: Equatable, Identifiable, Sendable, FetchableRecord {

    public let food: Food
    public let lastLoggedAt: Instant?
    public let lastLoggedGrams: Double?

    public var id: UUID {
        food.id
    }

    public init(row: Row) throws {
        food = try Food(row: row)
        lastLoggedAt = try row.decode(forColumn: "lastLoggedAt")
        lastLoggedGrams = try row.decode(forColumn: "lastLoggedGrams")
    }
}

public nonisolated extension ScreenQuery {

    static func library(ignoring deleted: Set<UUID> = []) -> Self where Value == [LibraryProduct] {
        Self { db in
            try LibraryProduct.fetchAll(db, sql: """
            SELECT f.*, u.lastLoggedAt, u.lastLoggedGrams
            FROM foods f
            LEFT JOIN (
                SELECT foodId, max(createdAt) AS lastLoggedAt, id AS lastEntryId, grams AS lastLoggedGrams
                FROM diaryEntries
                WHERE foodId IS NOT NULL \(excluding(deleted))
                GROUP BY foodId
            ) u ON u.foodId = f.id
            WHERE f.inLibrary
            ORDER BY u.lastLoggedAt DESC, u.lastEntryId DESC, f.name, f.id
            """, arguments: StatementArguments(deleted))
        }
    }

    static func recentProducts(in meal: Meal, limit: Int = 5, ignoring deleted: Set<UUID> = []) -> Self where Value == [Food] {
        Self { db in
            try Food.fetchAll(db, sql: """
            SELECT f.*
            FROM (
                SELECT foodId, max(createdAt) AS lastLoggedAt, id AS lastEntryId
                FROM diaryEntries
                WHERE meal = ? AND foodId IS NOT NULL \(excluding(deleted))
                GROUP BY foodId
            ) u
            JOIN foods f ON f.id = u.foodId
            WHERE f.inLibrary
            ORDER BY u.lastLoggedAt DESC, u.lastEntryId DESC
            LIMIT ?
            """, arguments: [meal] + StatementArguments(deleted) + [limit])
        }
    }

    static func recentRecipes(in meal: Meal, limit: Int = 5, ignoring deleted: Set<UUID> = []) -> Self where Value == [UUID] {
        Self { db in
            try UUID.fetchAll(db, sql: """
            SELECT r.id
            FROM (
                SELECT recipeId, max(createdAt) AS lastLoggedAt, id AS lastEntryId
                FROM diaryEntries
                WHERE meal = ? AND foodId IS NULL AND recipeId IS NOT NULL \(excluding(deleted))
                GROUP BY recipeId
            ) u
            JOIN recipes r ON r.id = u.recipeId
            WHERE r.inLibrary
            ORDER BY u.lastLoggedAt DESC, u.lastEntryId DESC
            LIMIT ?
            """, arguments: [meal] + StatementArguments(deleted) + [limit])
        }
    }

    static func lastLoggedGrams(ofProduct id: UUID, ignoring deleted: Set<UUID> = []) -> Self where Value == Double? {
        Self { db in
            try Double.fetchOne(db, sql: """
            SELECT grams FROM diaryEntries WHERE foodId = ? \(excluding(deleted)) ORDER BY createdAt DESC, id DESC LIMIT 1
            """, arguments: [id] + StatementArguments(deleted))
        }
    }

    static func lastLoggedGrams(ofRecipe id: UUID, ignoring deleted: Set<UUID> = []) -> Self where Value == Double? {
        Self { db in
            try Double.fetchOne(db, sql: """
            SELECT grams FROM diaryEntries WHERE recipeId = ? \(excluding(deleted)) ORDER BY createdAt DESC, id DESC LIMIT 1
            """, arguments: [id] + StatementArguments(deleted))
        }
    }

    static func search(_ text: String) -> Self where Value == [Food] {
        let wanted = SearchQuery(text)
        return Self { db in
            guard !wanted.isEmpty else { return [] }
            return try Food.fetchAll(db, sql: "SELECT * FROM foods WHERE inLibrary ORDER BY name, id")
                .filter { wanted.matches($0.name, $0.brand) }
        }
    }

    static func product(_ id: UUID) -> Self where Value == Food? {
        Self { db in try LocalRows.find(id, in: db) }
    }

    static func libraryProduct(barcode: String) -> Self where Value == Food? {
        Self { db in try LibraryLookup.product(barcode: barcode, in: db) }
    }

    static func libraryProduct(slug: String) -> Self where Value == Food? {
        Self { db in try LibraryLookup.product(slug: slug, in: db) }
    }

    static func recentIngredients(limit: Int = 50) -> Self where Value == [Food] {
        Self { db in
            try Food.fetchAll(db, sql: """
            SELECT * FROM foods WHERE lastUsedInRecipeAt IS NOT NULL ORDER BY lastUsedInRecipeAt DESC, id DESC LIMIT ?
            """, arguments: [limit])
        }
    }

    private static func excluding(_ deleted: Set<UUID>) -> String {
        guard !deleted.isEmpty else { return "" }
        return "AND id NOT IN (\(Array(repeating: "?", count: deleted.count).joined(separator: ", ")))"
    }
}
