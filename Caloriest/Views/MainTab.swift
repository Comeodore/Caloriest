import Foundation

nonisolated enum MainTab: String, CaseIterable, Identifiable {

    case calories
    case weight
    case recipes
    case profile

    var id: String {
        rawValue
    }

    var label: String {
        switch self {
        case .calories: String(localized: "Calories")
        case .weight: String(localized: "Weight")
        case .recipes: String(localized: "Recipes")
        case .profile: String(localized: "Profile")
        }
    }
}
