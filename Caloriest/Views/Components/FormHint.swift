import Foundation

struct FormHint: Equatable {

    let id = UUID()
    let text: String
    let isProblem: Bool

    static func problem(_ text: String) -> FormHint {
        FormHint(text: text, isProblem: true)
    }

    static func note(_ text: String) -> FormHint {
        FormHint(text: text, isProblem: false)
    }

    static var alreadyInRecipe: FormHint {
        .note(String(localized: "Already in the recipe"))
    }

    static func largestAmount(isLiquid: Bool) -> FormHint {
        .problem(String(localized: "Up to \(Quantity.amount(PortionClamp.portion.cap, isLiquid: isLiquid))"))
    }
}
