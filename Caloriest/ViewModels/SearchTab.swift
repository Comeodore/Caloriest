import Foundation

nonisolated enum SearchTab: String, CaseIterable, Identifiable {
    case library
    case recent

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .library: "Library"
        case .recent: "Recent"
        }
    }
}
