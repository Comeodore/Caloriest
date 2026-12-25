import Foundation

nonisolated enum WeightTenths {

    static var separator: String {
        Locale.current.decimalSeparator ?? "."
    }

    static func of(_ kg: Double) -> Int {
        Int((kg * 10).rounded())
    }
}
