import GRDB

public nonisolated enum Meal: String, Codable, CaseIterable, Sendable, DatabaseValueConvertible {
    case breakfast
    case lunch
    case dinner
    case snacks
}

public nonisolated struct FoodSource: RawRepresentable, Codable, Hashable, Sendable, DatabaseValueConvertible {

    public static let userCreated = FoodSource(rawValue: "user_created")
    public static let zakaz = FoodSource(rawValue: "zakaz")
    public static let silpo = FoodSource(rawValue: "silpo")
    public static let varus = FoodSource(rawValue: "varus")
    public static let off = FoodSource(rawValue: "off")
    public static let gemini = FoodSource(rawValue: "gemini")

    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

public nonisolated enum Sex: String, Codable, Sendable, DatabaseValueConvertible {
    case male
    case female
    case preferNotToSay = "prefer_not_to_say"
}

public nonisolated enum ActivityLevel: String, Codable, Sendable, DatabaseValueConvertible {
    case sedentary
    case light
    case moderate
    case active
    case veryActive = "very_active"
}

public nonisolated enum Goal: String, Codable, Sendable, DatabaseValueConvertible {
    case lose
    case maintain
    case gain
}
