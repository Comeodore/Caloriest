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
        case .calories: "Calories"
        case .weight: "Weight"
        case .recipes: "Recipes"
        case .profile: "Profile"
        }
    }
}
