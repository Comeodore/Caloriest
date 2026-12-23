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

    static func largestAmount(isLiquid: Bool) -> FormHint {
        .problem(String(localized: "The largest amount is \(Quantity.amount(PortionClamp.portion.cap, isLiquid: isLiquid))"))
    }
}
