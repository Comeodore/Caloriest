import Foundation

nonisolated enum Goal: String, Codable, CaseIterable {
    case lose
    case maintain
    case gain

    var title: String {
        switch self {
        case .lose: String(localized: "Lose weight")
        case .maintain: String(localized: "Keep my weight")
        case .gain: String(localized: "Gain weight")
        }
    }
}
