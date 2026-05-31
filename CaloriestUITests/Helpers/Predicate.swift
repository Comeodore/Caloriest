import XCTest

enum Predicate {

    case exists(Bool)
    case hittable(Bool)
    case enabled(Bool)
    case selected(Bool)
    case keyboardFocused(Bool)
    case labelContains(String)
    case labelContainsCaseInsensitive(String)
    case labelEquals(String)
    case valueEquals(String)
    case identifierContains(String)

    var nsPredicate: NSPredicate {
        switch self {
        case let .exists(value):
            NSPredicate(format: "exists == \(value)")
        case let .hittable(value):
            NSPredicate(format: "isHittable == \(value)")
        case let .enabled(value):
            NSPredicate(format: "isEnabled == \(value)")
        case let .selected(value):
            NSPredicate(format: "isSelected == \(value)")
        case let .keyboardFocused(value):
            NSPredicate(format: "hasKeyboardFocus == \(value)")
        case let .labelContains(substring):
            NSPredicate(format: "label CONTAINS %@", substring)
        case let .labelContainsCaseInsensitive(substring):
            NSPredicate(format: "label CONTAINS[c] %@", substring)
        case let .labelEquals(value):
            NSPredicate(format: "label == %@", value)
        case let .valueEquals(value):
            NSPredicate(format: "value == %@", value)
        case let .identifierContains(substring):
            NSPredicate(format: "identifier CONTAINS %@", substring)
        }
    }
}
