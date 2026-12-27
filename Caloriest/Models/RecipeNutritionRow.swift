import Foundation

nonisolated struct RecipeNutritionRow: Equatable, Identifiable {

    enum Kind: Equatable {
        case calories
        case protein
        case fat
        case carbs
        case weight(cooked: Bool)
    }

    let kind: Kind
    let whole: String
    let per100: String?

    var id: String {
        title
    }

    var title: String {
        switch kind {
        case .calories: String(localized: "Calories")
        case .protein: String(localized: "Protein")
        case .fat: String(localized: "Fat")
        case .carbs: String(localized: "Carbs")
        case .weight(cooked: true): String(localized: "Weight")
        case .weight(cooked: false): String(localized: "Weight before cooking")
        }
    }
}

extension Dish {

    var nutritionRows: [RecipeNutritionRow] {
        let weightG = RecipeMath.effectiveWeight(rawWeight: rawWeightG, cookedWeightG: cookedWeightG)
        return [
            RecipeNutritionRow(
                kind: .calories,
                whole: Quantity.kcal(totals.kcal),
                per100: per100Text(Quantity.kcal(per100g.kcal))
            ),
            macroRow(.protein, whole: totals.p, per100: per100g.p),
            macroRow(.fat, whole: totals.f, per100: per100g.f),
            macroRow(.carbs, whole: totals.c, per100: per100g.c),
            RecipeNutritionRow(
                kind: .weight(cooked: cookedWeightG != nil),
                whole: Quantity.amount(weightG.rounded(), isLiquid: isLiquid),
                per100: nil
            )
        ]
    }

    private func macroRow(_ kind: RecipeNutritionRow.Kind, whole: Double, per100: Double) -> RecipeNutritionRow {
        RecipeNutritionRow(
            kind: kind,
            whole: totals.areMacrosUnknown ? "—" : Quantity.wholeGrams(whole),
            per100: per100Text(totals.areMacrosUnknown ? "—" : Quantity.amount(per100, isLiquid: false))
        )
    }

    private func per100Text(_ text: String) -> String? {
        RecipeMath.isFixed(cookedWeightG: cookedWeightG) ? nil : text
    }
}
