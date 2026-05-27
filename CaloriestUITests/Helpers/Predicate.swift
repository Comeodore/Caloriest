import XCTest

enum Predicate {

    case exists(Bool)
    case hittable(Bool)
    case enabled(Bool)
    case selected(Bool)
    case keyboardFocused(Bool)
    case labelContains(String)
    case labelEquals(String)
    case valueEquals(String)
    case identifierContains(String)

    var nsPredicate: NSPredicate {
        switch self {
        case .exists(let value):
            return NSPredicate(format: "exists == \(value)")
        case .hittable(let value):
            return NSPredicate(format: "isHittable == \(value)")
        case .enabled(let value):
            return NSPredicate(format: "isEnabled == \(value)")
        case .selected(let value):
            return NSPredicate(format: "isSelected == \(value)")
        case .keyboardFocused(let value):
            return NSPredicate(format: "hasKeyboardFocus == \(value)")
        case .labelContains(let substring):
            return NSPredicate(format: "label CONTAINS %@", substring)
        case .labelEquals(let value):
            return NSPredicate(format: "label == %@", value)
        case .valueEquals(let value):
            return NSPredicate(format: "value == %@", value)
        case .identifierContains(let substring):
            return NSPredicate(format: "identifier CONTAINS %@", substring)
        }
    }
}
