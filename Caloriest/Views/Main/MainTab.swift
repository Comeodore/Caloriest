import Foundation

enum MainTab: String, CaseIterable, Identifiable {

    case calories
    case profile

    var id: String {
        rawValue
    }

    var label: String {
        switch self {
        case .calories: "Calories"
        case .profile: "Profile"
        }
    }
}
