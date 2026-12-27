import Foundation

nonisolated struct MacroSplit: Equatable, Hashable {

    static let `default` = MacroSplit(protein: 0.30, fat: 0.30, carbs: 0.40)

    var protein: Double
    var fat: Double
    var carbs: Double
}
