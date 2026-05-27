import Foundation

public enum UsernamePillState: Equatable, Sendable {
    case empty
    case short
    case invalid
    case available
    case taken
}
