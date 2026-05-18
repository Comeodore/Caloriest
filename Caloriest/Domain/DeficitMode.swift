import Foundation

enum DeficitMode: Equatable, Sendable {
    case maintain
    case light
    case optimal
    case aggressive
    case custom(percent: Double)

    var signedFraction: Double {
        switch self {
        case .maintain:   return 0.0
        case .light:      return -0.10
        case .optimal:    return -0.15
        case .aggressive: return -0.20
        case .custom(let p):
            let clamped = max(-30, min(30, p))
            return clamped / 100.0
        }
    }
}
