import Foundation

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
        case .other: "Snacks/Other"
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
