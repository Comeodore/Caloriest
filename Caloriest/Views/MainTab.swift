import Foundation

nonisolated enum MainTab: String, CaseIterable, Identifiable {

    case calories
    case recipes
    case profile

    var id: String {
        rawValue
    }

    var label: String {
        switch self {
        case .calories: "Calories"
        case .recipes: "Recipes"
        case .profile: "Profile"
        }
    }
}
