import Foundation

nonisolated enum WriteSubject: String {
    case diary
    case product
    case recipe
    case weight
    case measurements
    case dailyTarget
    case plan
    case profile

    var refusalMessage: String {
        switch self {
        case .diary:
            String(localized: "A change in your diary was not accepted, so it was undone. Please make it again.")
        case .product:
            String(localized: "A change to a product was not accepted, so it was undone. Please make it again.")
        case .recipe:
            String(localized: "A change to a recipe was not accepted, so it was undone. Please make it again.")
        case .weight:
            String(localized: "Your weight was not accepted, so it was undone. Please log it again.")
        case .measurements:
            String(localized: "Your measurements were not accepted, so they were undone. Please enter them again.")
        case .dailyTarget:
            String(localized: "Your new daily target was not accepted, so it was undone. Please set it again.")
        case .plan:
            String(localized: "The change to your plan was not accepted, so it was undone. Please make it again.")
        case .profile:
            String(localized: "Your profile was not accepted. Please sign out, sign in and try again.")
        }
    }
}
