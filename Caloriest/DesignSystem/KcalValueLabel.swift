import SwiftUI

struct KcalValueLabel: View {
    let value: String
    let unit: String
    let spacing: CGFloat
    let valueFont: Font
    let valueKerning: CGFloat
    let valueColor: Color
    let unitFont: Font
    let unitKerning: CGFloat
    let unitColor: Color
    let valueTransition: AnyView?

    init(
        value: String,
        unit: String = String(localized: "kcal"),
        spacing: CGFloat = 2,
        valueFont: Font = AppFont.kcalRowValue,
        valueKerning: CGFloat = -0.4,
        valueColor: Color = AppColor.textPrimary,
        unitFont: Font = AppFont.kcalUnitSmall,
        unitKerning: CGFloat = 0,
        unitColor: Color = AppColor.textSecondary,
        valueTransition: AnyView? = nil
    ) {
        self.value = value
        self.unit = unit
        self.spacing = spacing
        self.valueFont = valueFont
        self.valueKerning = valueKerning
        self.valueColor = valueColor
        self.unitFont = unitFont
        self.unitKerning = unitKerning
        self.unitColor = unitColor
        self.valueTransition = valueTransition
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: spacing) {
            if let valueTransition {
                valueTransition
            } else {
                Text(value)
                    .font(valueFont)
                    .kerning(valueKerning)
                    .foregroundStyle(valueColor)
            }
            Text(unit)
                .font(unitFont)
                .kerning(unitKerning)
                .foregroundStyle(unitColor)
                .fixedSize()
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}
