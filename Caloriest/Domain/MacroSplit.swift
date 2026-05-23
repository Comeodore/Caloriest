import Foundation

nonisolated struct MacroSplit: Codable, Equatable, Hashable {

    enum CodingKeys: String, CodingKey {
        case protein = "p"
        case fat = "f"
        case carbs = "c"
    }

    static let `default` = MacroSplit(protein: 0.30, fat: 0.30, carbs: 0.40)

    var protein: Double
    var fat: Double
    var carbs: Double

    var isValid: Bool {
        abs((protein + fat + carbs) - 1.0) < 1e-6
            && protein >= 0
            && fat >= 0
            && carbs >= 0
    }
}
