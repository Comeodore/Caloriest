import Foundation
import FirebaseFirestore

struct DiaryEntry: Codable, Identifiable, Sendable, Equatable {
    @DocumentID var id: String?

    var day: String

    var meal: Meal

    var foodId: String?
    var dishId: String?
    var grams: Double
    var cachedMacros: CachedMacros

    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?

    var name: String?
}

extension DiaryEntry {

    // swiftlint:disable:next force_unwrapping
    var calendarDay: CalendarDay { CalendarDay(iso: day)! }
}

enum Meal: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case breakfast
    case lunch
    case dinner
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .lunch:     return "Lunch"
        case .dinner:    return "Dinner"
        case .other:     return "Other"
        }
    }

    var sortOrder: Int {
        switch self {
        case .breakfast: return 0
        case .lunch:     return 1
        case .dinner:    return 2
        case .other:     return 3
        }
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "breakfast":      self = .breakfast
        case "lunch":          self = .lunch
        case "dinner":         self = .dinner
        case "other", "snack": self = .other
        default:
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown Meal rawValue: \(raw)"
            )
        }
    }
}

struct CachedMacros: Codable, Sendable, Equatable {

    var kcal: Double

    var p: Double

    var f: Double

    var c: Double

    static let zero = CachedMacros(kcal: 0, p: 0, f: 0, c: 0)

    static func + (lhs: CachedMacros, rhs: CachedMacros) -> CachedMacros {
        CachedMacros(
            kcal: lhs.kcal + rhs.kcal,
            p: lhs.p + rhs.p,
            f: lhs.f + rhs.f,
            c: lhs.c + rhs.c
        )
    }
}
