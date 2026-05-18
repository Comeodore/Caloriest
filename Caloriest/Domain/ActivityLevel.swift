import Foundation

enum ActivityLevel: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive

    var multiplier: Double {
        switch self {
        case .sedentary:  return 1.2
        case .light:      return 1.375
        case .moderate:   return 1.55
        case .active:     return 1.725
        case .veryActive: return 1.9
        }
    }
}
