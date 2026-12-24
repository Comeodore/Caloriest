import Foundation
import GRDB

public nonisolated enum Picture: Equatable, Sendable {
    case product(slug: String)
    case recipe(photoId: String)
}

public nonisolated struct DiaryLine: Equatable, Identifiable, Sendable, FetchableRecord {

    public let entry: DiaryEntry
    public let name: String
    public let brand: String?
    public let emoji: String?
    public let picture: Picture?
    public let isLiquid: Bool
    public let servingG: Double?

    public var id: UUID {
        entry.id
    }

    public init(row: Row) throws {
        entry = try DiaryEntry(row: row)
        name = try row.decode(forColumn: "name")
        brand = try row.decode(forColumn: "brand")
        emoji = try row.decode(forColumn: "emoji")
        isLiquid = try row.decode(forColumn: "isLiquid")
        servingG = try row.decode(forColumn: "servingG")
        let slug: String? = try row.decode(forColumn: "pictureSlug")
        let photoId: String? = try row.decode(forColumn: "photoId")
        picture = slug.map(Picture.product) ?? photoId.map(Picture.recipe)
    }
}

nonisolated extension DiaryLine {
    static let joined = """
    SELECT e.*,
           coalesce(f.name, r.name) AS name,
           f.brand AS brand,
           coalesce(f.emoji, r.emoji) AS emoji,
           coalesce(f.isLiquid, r.isLiquid) AS isLiquid,
           f.servingG AS servingG,
           CASE WHEN f.hasImage THEN f.catalogSlug END AS pictureSlug,
           r.photoId AS photoId
    FROM diaryEntries e
    LEFT JOIN foods f ON f.id = e.foodId
    LEFT JOIN recipes r ON r.id = e.recipeId
    """
}

public nonisolated struct DayTotals: Equatable, Sendable {

    public var kcal: Double
    public var macros: Macros?
}

public nonisolated extension ScreenQuery {

    static func day(_ day: CalendarDay) -> Self where Value == [DiaryLine] {
        Self { db in
            try DiaryLine.fetchAll(db, sql: DiaryLine.joined + " WHERE e.day = ? ORDER BY e.createdAt, e.id", arguments: [day])
        }
    }

    static func totals(of day: CalendarDay) -> Self where Value == DayTotals {
        Self { db in
            let row = try Row.fetchOne(db, sql: """
            SELECT total(kcal) AS kcal, sum(proteinG) AS protein, sum(fatG) AS fat, sum(carbsG) AS carbs
            FROM diaryEntries WHERE day = ?
            """, arguments: [day])
            return DayTotals(
                kcal: row?["kcal"] ?? 0,
                macros: Macros(protein: row?["protein"], fat: row?["fat"], carbs: row?["carbs"])
            )
        }
    }

    static func loggedDays(in range: ClosedRange<CalendarDay>) -> Self where Value == Set<CalendarDay> {
        Self { db in
            try CalendarDay.fetchSet(
                db,
                sql: "SELECT DISTINCT day FROM diaryEntries WHERE day BETWEEN ? AND ?",
                arguments: [range.lowerBound, range.upperBound]
            )
        }
    }

    static func entryCount(ofProduct id: UUID) -> Self where Value == Int {
        Self { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM diaryEntries WHERE foodId = ?", arguments: [id]) ?? 0
        }
    }

    static func hasLoggedAnything() -> Self where Value == Bool {
        Self { db in
            try Bool.fetchOne(db, sql: "SELECT EXISTS (SELECT 1 FROM diaryEntries)") ?? false
        }
    }
}
