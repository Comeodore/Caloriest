import SwiftUI

struct PortionChipsRow: View {

    private static let multipliers: [Double] = [0.5, 1, 2]

    let serving: Double?
    var offered: Double?
    var packageGrams: Double?
    let isLiquid: Bool
    let onSelect: (Double) -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let serving {
                namedChip("Serving", grams: serving, nameColor: AppColor.accentSystem, fill: AppColor.accentTint)
                multiplierChip(0.5, of: serving)
                multiplierChip(2, of: serving)
            } else if let offered, offered > 0 {
                ForEach(Self.multipliers, id: \.self) { factor in
                    multiplierChip(factor, of: offered)
                }
            }
            if let packageGrams, !PortionClamp.sameGrams(packageGrams, serving) {
                namedChip("Pack", grams: packageGrams, nameColor: AppColor.textSecondary, fill: AppColor.bgTint)
            }
        }
    }

    private func namedChip(_ name: LocalizedStringKey, grams: Double, nameColor: Color, fill: Color) -> some View {
        chip(grams: grams, fill: fill) {
            VStack(spacing: 1) {
                Text(name)
                    .font(.system(size: 10, weight: .semibold))
                    .kerning(0.6)
                    .textCase(.uppercase)
                    .foregroundStyle(nameColor)
                Text(verbatim: NutritionBasis.amountLabel(grams: grams, isLiquid: isLiquid))
                    .font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(AppColor.textPrimary)
            }
        }
    }

    private func multiplierChip(_ factor: Double, of base: Double) -> some View {
        chip(grams: PortionClamp.portion.scaled(base, by: factor), fill: AppColor.bgTint) {
            Text(verbatim: "\(Quantity.number(factor))×")
                .font(AppFont.chipLabel)
                .foregroundStyle(AppColor.textPrimary)
        }
    }

    private func chip(grams: Double, fill: Color, @ViewBuilder label: () -> some View) -> some View {
        Button {
            onSelect(grams)
        } label: {
            label()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule(style: .continuous).fill(fill))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
