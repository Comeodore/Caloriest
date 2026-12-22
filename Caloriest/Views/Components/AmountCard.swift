import SwiftUI

struct AmountCard: View {

    @Binding var text: String
    @Binding var isFocused: Bool
    let isLiquid: Bool
    let onChange: (String) -> Void
    let onStep: (AmountStep) -> Void

    var body: some View {
        CaloriesCardSurface(padding: 20) {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    stepButton(.less, systemImage: "minus")
                    NumericTextField(
                        text: $text,
                        isFocused: $isFocused,
                        maxIntDigits: NutritionLimits.portionTypedDigits,
                        precision: 1,
                        font: AppUIFont.numericInput,
                        textColor: UIColor(AppColor.textPrimary),
                        tintColor: UIColor(AppColor.accentSystem),
                        alignment: .center,
                        placeholder: "0",
                        kerning: -1.2,
                        selectsTextOnFocus: true,
                        onChange: onChange
                    )
                    .frame(maxWidth: .infinity)
                    stepButton(.more, systemImage: "plus")
                }
                Text(MacroFormat.unitLong(isLiquid: isLiquid))
                    .font(AppFont.caption1)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
    }

    private func stepButton(_ step: AmountStep, systemImage: String) -> some View {
        Button {
            onStep(step)
        } label: {
            ZStack {
                Circle().fill(AppColor.bgTint)
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(AppColor.textPrimary)
            }
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}
