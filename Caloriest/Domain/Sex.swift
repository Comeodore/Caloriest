import Foundation

nonisolated enum Sex: String, Codable, Sendable, CaseIterable {
    case male
    case female
    case preferNotToSay
}
