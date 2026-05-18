import Foundation

enum Goal: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case lose
    case maintain
    case gain
}
