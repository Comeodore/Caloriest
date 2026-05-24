@preconcurrency import FirebaseFirestore
import Foundation

struct DiaryEntry: Codable, Identifiable, Equatable {

    @DocumentID var id: String?
    var day: String
    var meal: Meal
    var foodId: String?
    var dishId: String?
    var grams: Double
    var cachedMacros: CachedMacros
    var name: String?
    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?
}

extension DiaryEntry {

    var calendarDay: CalendarDay? {
        CalendarDay(iso: day)
    }
}

nonisolated enum Meal: String, Codable, CaseIterable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case other

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "breakfast": self = .breakfast
        case "lunch": self = .lunch
        case "dinner": self = .dinner
        case "other", "snack": self = .other
        default:
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown Meal rawValue: \(raw)"
            )
        }
    }

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .other: "Snacks"
        }
    }

    var sortOrder: Int {
        switch self {
        case .breakfast: 0
        case .lunch: 1
        case .dinner: 2
        case .other: 3
        }
    }
}

nonisolated struct CachedMacros: Codable, Equatable {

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
