import Foundation

public enum Goal: String, Codable, CaseIterable, Sendable {
    case lose
    case maintain
    case gain
}
