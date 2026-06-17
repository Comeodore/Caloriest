import Foundation

public enum SearchTab: String, CaseIterable, Identifiable, Sendable {
    case library
    case recent

    public var id: String {
        rawValue
    }

    public var displayName: String {
        switch self {
        case .library: "Library"
        case .recent: "Recent"
        }
    }
}
