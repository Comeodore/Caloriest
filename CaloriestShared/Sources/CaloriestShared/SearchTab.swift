import Foundation

public enum SearchTab: String, CaseIterable, Identifiable, Sendable {
    case library
    case recent
    case favorites

    public var id: String {
        rawValue
    }

    public var displayName: String {
        switch self {
        case .library: "Library"
        case .recent: "Recent"
        case .favorites: "Favorites"
        }
    }
}
