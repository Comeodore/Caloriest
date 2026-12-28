import Foundation

nonisolated enum Macro: CaseIterable {
    case protein
    case fat
    case carbs

    var kcalPerGram: Double {
        switch self {
        case .protein, .carbs: 4
        case .fat: 9
        }
    }
}

nonisolated extension MacroSplit {

    subscript(_ macro: Macro) -> Double {
        switch macro {
        case .protein: protein
        case .fat: fat
        case .carbs: carbs
        }
    }
}

nonisolated extension MacroGrams {

    subscript(_ macro: Macro) -> Double {
        switch macro {
        case .protein: protein
        case .fat: fat
        case .carbs: carbs
        }
    }

    var split: MacroSplit? {
        MacroMath.split(fromGramsProtein: protein, fat: fat, carbs: carbs)
    }
}
