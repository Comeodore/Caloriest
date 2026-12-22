import Foundation

nonisolated enum Sex: String, Codable, CaseIterable {
    case male
    case female
    case preferNotToSay

    var title: String {
        switch self {
        case .male: String(localized: "Male")
        case .female: String(localized: "Female")
        case .preferNotToSay: String(localized: "Prefer not to say")
        }
    }
}
