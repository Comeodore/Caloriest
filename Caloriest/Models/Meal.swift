import Foundation

nonisolated enum Meal: String, Codable, CaseIterable, Identifiable {

    case breakfast
    case lunch
    case dinner
    case snacks

    var id: String {
        rawValue
    }

    static func usual(atHour hour: Int) -> Meal {
        switch hour {
        case 4..<11: .breakfast
        case 11..<16: .lunch
        case 17..<22: .dinner
        default: .snacks
        }
    }

    var displayName: String {
        switch self {
        case .breakfast: String(localized: "Breakfast")
        case .lunch: String(localized: "Lunch")
        case .dinner: String(localized: "Dinner")
        case .snacks: String(localized: "Snacks")
        }
    }

    var addTitle: String {
        switch self {
        case .breakfast: String(localized: "Add to Breakfast")
        case .lunch: String(localized: "Add to Lunch")
        case .dinner: String(localized: "Add to Dinner")
        case .snacks: String(localized: "Add to Snacks")
        }
    }

    var addedMessage: String {
        switch self {
        case .breakfast: String(localized: "Added to Breakfast")
        case .lunch: String(localized: "Added to Lunch")
        case .dinner: String(localized: "Added to Dinner")
        case .snacks: String(localized: "Added to Snacks")
        }
    }

    var recentTitle: String {
        switch self {
        case .breakfast: String(localized: "Recent in Breakfast")
        case .lunch: String(localized: "Recent in Lunch")
        case .dinner: String(localized: "Recent in Dinner")
        case .snacks: String(localized: "Recent in Snacks")
        }
    }

    var sortOrder: Int {
        switch self {
        case .breakfast: 0
        case .lunch: 1
        case .dinner: 2
        case .snacks: 3
        }
    }
}
