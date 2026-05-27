import Foundation

public enum MainTab: String, CaseIterable, Identifiable, Sendable {

    case calories
    case profile

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .calories: "Calories"
        case .profile: "Profile"
        }
    }
}
