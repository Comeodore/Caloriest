import Foundation

nonisolated enum Goal: String, Codable, CaseIterable {
    case lose
    case maintain
    case gain
}
