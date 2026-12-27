import Foundation

nonisolated enum AmountStep {

    case less
    case more

    private static let smallAmount: Double = 10

    func next(from grams: Double) -> Double {
        switch self {
        case .less:
            grams <= Self.smallAmount ? grams.rounded(.up) - 1 : ((grams / 10).rounded(.up) - 1) * 10
        case .more:
            grams < Self.smallAmount ? grams.rounded(.down) + 1 : ((grams / 10).rounded(.down) + 1) * 10
        }
    }
}
