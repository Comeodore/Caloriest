import SwiftUI

struct PortionChipsRow: View {

    private static let chipHeight: CGFloat = 36
    private static let multiplierWidth: CGFloat = 56
    private static let portionPadding: CGFloat = 15
    private static let captionFont = Font.system(size: 10, weight: .semibold, design: .default)
    private static let valueFont = Font.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit()

    let portion: Double
    let isLiquid: Bool
    let onSelect: (Double) -> Void

    var body: some View {
        HStack(spacing: 10) {
            portionChip
            multiplierChip("0.5×", grams: scaled(by: 0.5))
            multiplierChip("2×", grams: scaled(by: 2))
            Spacer(minLength: 0)
        }
    }

    private var portionChip: some View {
        Button {
            onSelect(portion)
        } label: {
            VStack(spacing: 1) {
                Text("Set portion")
                    .font(Self.captionFont)
                    .kerning(0.6)
                    .textCase(.uppercase)
                    .foregroundStyle(AppColor.accentSystem)
                    .lineLimit(1)
                Text("\(MacroFormat.oneDecimal(portion)) \(unit)")
                    .font(Self.valueFont)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, Self.portionPadding)
            .frame(minHeight: Self.chipHeight)
            .background(
                Capsule(style: .continuous)
                    .fill(AppColor.accentTint)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func multiplierChip(_ label: String, grams: Double) -> some View {
        Button {
            onSelect(grams)
        } label: {
            Text(label)
                .font(AppFont.chipLabel)
                .foregroundStyle(AppColor.textPrimary)
                .frame(minWidth: Self.multiplierWidth, minHeight: Self.chipHeight)
                .background(
                    Capsule(style: .continuous)
                        .fill(AppColor.bgTint)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var unit: String {
        MacroFormat.unitShort(isLiquid: isLiquid)
    }

    private func scaled(by factor: Double) -> Double {
        PortionClamp.portion.clamp((portion * factor).rounded())
    }
}
