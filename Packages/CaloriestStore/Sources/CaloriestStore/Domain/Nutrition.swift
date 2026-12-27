import Foundation

public nonisolated struct Macros: Hashable, Sendable {

    public static let zero = Macros(protein: 0, fat: 0, carbs: 0)

    public var protein: Double
    public var fat: Double
    public var carbs: Double

    public init(protein: Double, fat: Double, carbs: Double) {
        self.protein = protein
        self.fat = fat
        self.carbs = carbs
    }

    init?(protein: Double?, fat: Double?, carbs: Double?) {
        guard let protein, let fat, let carbs else { return nil }
        self.init(protein: protein, fat: fat, carbs: carbs)
    }

    func scaled(by factor: Double) -> Macros {
        Macros(protein: protein * factor, fat: fat * factor, carbs: carbs * factor)
    }

    static func + (lhs: Macros, rhs: Macros) -> Macros {
        Macros(protein: lhs.protein + rhs.protein, fat: lhs.fat + rhs.fat, carbs: lhs.carbs + rhs.carbs)
    }
}

public nonisolated struct Nutrition: Hashable, Sendable {

    public static let zero = Nutrition(kcal: 0, macros: .zero)

    public var kcal: Double
    public var macros: Macros?

    public init(kcal: Double, macros: Macros?) {
        self.kcal = kcal
        self.macros = macros
    }

    public func scaled(by factor: Double) -> Nutrition {
        Nutrition(kcal: kcal * factor, macros: macros?.scaled(by: factor))
    }

    static func + (lhs: Nutrition, rhs: Nutrition) -> Nutrition {
        let macros: Macros? = if let left = lhs.macros, let right = rhs.macros { left + right } else { nil }
        return Nutrition(kcal: lhs.kcal + rhs.kcal, macros: macros)
    }
}

nonisolated extension Double {

    func rounded(places: Int) -> Double {
        let scale = pow(10, Double(places))
        return (self * scale).rounded() / scale
    }
}
