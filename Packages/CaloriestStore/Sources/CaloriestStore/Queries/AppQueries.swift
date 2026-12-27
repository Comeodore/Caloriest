import Foundation
import GRDB

public nonisolated struct Pair<First: Equatable & Sendable, Second: Equatable & Sendable>: Equatable, Sendable {
    public let first: First
    public let second: Second
}

public nonisolated extension ScreenQuery {
    func map<Other: Equatable & Sendable>(_ transform: @escaping @Sendable (Value) -> Other) -> ScreenQuery<Other> {
        ScreenQuery<Other> { db in try transform(fetch(db)) }
    }

    func with<Other: Equatable & Sendable>(_ other: ScreenQuery<Other>) -> ScreenQuery<Pair<Value, Other>> {
        ScreenQuery<Pair<Value, Other>> { db in try Pair(first: fetch(db), second: other.fetch(db)) }
    }

    static func syncState() -> Self where Value == SyncState? {
        Self { db in try SyncState.current(in: db) }
    }

    static func dailyTargets() -> Self where Value == [DailyTarget] {
        Self { db in try DailyTarget.fetchAll(db, sql: "SELECT * FROM dailyTargets ORDER BY firstDay") }
    }

    static func libraryFoods() -> Self where Value == [Food] {
        Self { db in try Food.fetchAll(db, sql: "SELECT * FROM foods WHERE inLibrary ORDER BY name, id") }
    }

    static func recentLines(limit: Int) -> Self where Value == [DiaryLine] {
        Self { db in
            try DiaryLine.fetchAll(db, sql: DiaryLine.joined + " ORDER BY e.createdAt DESC, e.id DESC LIMIT ?", arguments: [limit])
        }
    }

    static func anyProduct(barcode: String) -> Self where Value == Food? {
        Self { db in
            guard let barcode = Barcode.gtin14(barcode) else { return nil }
            return try Food.fetchOne(
                db,
                sql: """
                SELECT * FROM foods WHERE barcode = ? AND \(ReceivedRecipes.leavesOut)
                ORDER BY inLibrary DESC, createdAt DESC, id LIMIT 1
                """,
                arguments: [barcode]
            )
        }
    }
}
