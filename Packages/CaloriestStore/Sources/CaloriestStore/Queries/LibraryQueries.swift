import Foundation
import GRDB

public nonisolated extension ScreenQuery {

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
}
