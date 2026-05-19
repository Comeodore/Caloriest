import Foundation

nonisolated enum Goal: String, Codable, Sendable, CaseIterable {
    case lose
    case maintain
    case gain
}
