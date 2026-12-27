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
                    StepButton(systemImage: "minus") { onStep(.less) }
                    NumericTextField(
                        text: $text,
                        isFocused: $isFocused,
                        limit: .amount(isLiquid: isLiquid),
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
                    StepButton(systemImage: "plus") { onStep(.more) }
                }
                Text(MacroFormat.unitLong(isLiquid: isLiquid))
                    .font(AppFont.caption1)
                    .foregroundStyle(AppColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
    }
}
