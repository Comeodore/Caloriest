import Foundation

nonisolated struct MacroTargetsG: Codable, Equatable {

    enum CodingKeys: String, CodingKey {
        case protein = "p"
        case fat = "f"
        case carbs = "c"
    }

    var protein: Double
    var fat: Double
    var carbs: Double
}
