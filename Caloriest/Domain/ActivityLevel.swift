import Foundation

nonisolated enum ActivityLevel: String, Codable, CaseIterable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive

    var multiplier: Double {
        switch self {
        case .sedentary: 1.2
        case .light: 1.375
        case .moderate: 1.55
        case .active: 1.725
        case .veryActive: 1.9
        }
    }
    var title: String {
        switch self {
        case .sedentary: String(localized: "Mostly sitting")
        case .light: String(localized: "Lightly active")
        case .moderate: String(localized: "Moderately active")
        case .active: String(localized: "Active")
        case .veryActive: String(localized: "Very active")
        }
    }
}
