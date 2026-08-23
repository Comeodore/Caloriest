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
                Text("Per portion · \(NutritionBasis.amountLabel(grams: portion, isLiquid: isLiquid))")
                    .tag(NutritionBasis.perPortion)
            }
            .pickerStyle(.inline)
            .menuActionDismissBehavior(.disabled)
        }
    }
}
