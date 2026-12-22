import SwiftUI

struct PortionEditRow: View {

    @Binding var text: String
    @Binding var isFocused: Bool
    let isLiquid: Bool
    let onCommit: () -> Void

    var body: some View {
        CaloriesCardSurface(padding: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("One serving")
                        .font(AppFont.subhead)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("Saved to this product")
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                }
                Spacer(minLength: 0)
                NumericChipField(
                    text: $text,
                    isFocused: $isFocused,
                    maxIntDigits: NutritionLimits.portionTypedDigits,
                    precision: 1,
                    font: AppUIFont.amountField,
                    unit: MacroFormat.unitShort(isLiquid: isLiquid),
                    unitFont: UIFont.systemFont(ofSize: 13),
                    placeholder: "\u{2014}",
                    cornerRadius: 9,
                    horizontalPadding: 10,
                    verticalPadding: 6,
                    onCommit: onCommit
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
}
