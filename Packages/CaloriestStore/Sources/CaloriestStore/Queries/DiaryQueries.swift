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
    public let picture: Picture?
    public let isLiquid: Bool
    public let isReceived: Bool

    public var id: UUID {
        entry.id
    }

    public init(row: Row) throws {
        entry = try DiaryEntry(row: row)
        name = try row.decode(forColumn: "name")
        brand = try row.decode(forColumn: "brand")
        isLiquid = try row.decode(forColumn: "isLiquid")
        isReceived = try row.decode(forColumn: "isReceived")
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
           coalesce(f.isLiquid, r.isLiquid) AS isLiquid,
           coalesce(r.isReceived, 0) AS isReceived,
           CASE WHEN f.hasImage THEN f.catalogSlug END AS pictureSlug,
           r.photoId AS photoId
    FROM diaryEntries e
    LEFT JOIN foods f ON f.id = e.foodId
    LEFT JOIN recipes r ON r.id = e.recipeId
    """
}

public nonisolated extension ScreenQuery {

    static func day(_ day: CalendarDay) -> Self where Value == [DiaryLine] {
        Self { db in
            try DiaryLine.fetchAll(db, sql: DiaryLine.joined + " WHERE e.day = ? ORDER BY e.createdAt, e.id", arguments: [day])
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
}
