import Foundation

nonisolated struct DiaryEntry: Identifiable, Equatable {

    var id: String?
    var day: String
    var meal: Meal
    var foodId: String?
    var dishId: String?
    var grams: Double
    var cachedMacros: CachedMacros
    var name: String?
    var brand: String?
    var isLiquid: Bool?
    var emoji: String?
    var imageURL: String?
    var createdAt: Date?
    var updatedAt: Date?
}

extension DiaryEntry {

    var calendarDay: CalendarDay? {
        CalendarDay(iso: day)
    }
}

nonisolated struct CachedMacros: Codable, Hashable {

    static let zero = CachedMacros(kcal: 0, p: 0, f: 0, c: 0)

    var kcal: Double
    var p: Double
    var f: Double
    var c: Double

    static func + (lhs: CachedMacros, rhs: CachedMacros) -> CachedMacros {
        CachedMacros(
            kcal: lhs.kcal + rhs.kcal,
            p: lhs.p + rhs.p,
            f: lhs.f + rhs.f,
            c: lhs.c + rhs.c
        )
    }
}
