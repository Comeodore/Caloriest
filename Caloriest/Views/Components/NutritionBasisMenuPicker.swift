import SwiftUI

struct NutritionBasisMenuPicker: View {

    let portionGrams: Double?
    let isLiquid: Bool

    @AppStorage(NutritionBasis.storageKey) private var basis: NutritionBasis = .per100

    var body: some View {
        if let portion = NutritionBasis.switchablePortion(portionGrams) {
            Picker("Nutrition basis", selection: $basis) {
                Text("Per \(NutritionBasis.amountLabel(grams: 100, isLiquid: isLiquid))")
                    .tag(NutritionBasis.per100)
                Text("Per serving · \(NutritionBasis.amountLabel(grams: portion, isLiquid: isLiquid))")
                    .tag(NutritionBasis.perPortion)
            }
            .pickerStyle(.inline)
            .menuActionDismissBehavior(.disabled)
        }
    }
}

struct EntryBasisMenuPicker: View {

    @Binding var basis: NutritionBasis
    let eatenGrams: Double
    let eatenLabel: String
    let portionGrams: Double?
    let isLiquid: Bool

    var body: some View {
        let choices = NutritionBasis.entryChoices(eatenGrams: eatenGrams, portionGrams: portionGrams)
        if choices.count > 1 {
            Picker("Nutrition basis", selection: $basis) {
                ForEach(choices, id: \.self) { choice in
                    title(of: choice).tag(choice)
                }
            }
            .pickerStyle(.inline)
            .menuActionDismissBehavior(.disabled)
        }
    }

    private func title(of choice: NutritionBasis) -> Text {
        switch choice {
        case .eaten: Text("Eaten · \(eatenLabel)")
        case .per100: Text("Per \(NutritionBasis.amountLabel(grams: 100, isLiquid: isLiquid))")
        case .perPortion: Text("Per serving · \(NutritionBasis.amountLabel(grams: portionGrams ?? 0, isLiquid: isLiquid))")
        }
    }
}
