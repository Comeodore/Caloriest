import Foundation

nonisolated enum MeasureUnit {

    case kilograms
    case centimeters

    var short: String {
        switch self {
        case .kilograms: String(localized: "kg")
        case .centimeters: String(localized: "cm")
        }
    }

    func text(_ value: Double) -> String {
        switch self {
        case .kilograms: Quantity.kilograms(value)
        case .centimeters: Quantity.centimeters(value)
        }
    }
}
