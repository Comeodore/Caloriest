import Foundation

enum UnitDefaults {
    enum HeightUnit: Equatable, Sendable {
        case centimetres
        case feetInches
    }

    enum WeightUnit: Equatable, Sendable {
        case kilograms
        case pounds
    }

    static var defaultHeightUnit: HeightUnit {
        Locale.current.measurementSystem == .us ? .feetInches : .centimetres
    }

    static var defaultWeightUnit: WeightUnit {
        Locale.current.measurementSystem == .us ? .pounds : .kilograms
    }
}
