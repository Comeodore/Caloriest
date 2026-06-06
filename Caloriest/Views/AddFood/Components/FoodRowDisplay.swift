import SwiftUI

struct FoodRowDisplay: View {

    let name: String
    let kcalPer100g: Double?
    let macrosPer100g: CachedMacros?
    let foodId: String?
    let onTap: () -> Void

    init(
        name: String,
        kcalPer100g: Double? = nil,
        macrosPer100g: CachedMacros? = nil,
        foodId: String? = nil,
        onTap: @escaping () -> Void
    ) {
        self.name = name
        self.kcalPer100g = kcalPer100g
        self.macrosPer100g = macrosPer100g
        self.foodId = foodId
        self.onTap = onTap
    }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 10) {
                FoodThumb(foodId: foodId, name: name, size: 36, radius: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let macroLine {
                        Text(macroLine)
                            .font(AppFont.caption1.monospacedDigit())
                            .foregroundStyle(AppColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let kcalPer100g {
                    KcalValueLabel(value: KcalFormat.plain(kcalPer100g))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var macroLine: String? {
        guard let macrosPer100g else { return nil }
        return "\(grams(macrosPer100g.p))P · \(grams(macrosPer100g.f))F · \(grams(macrosPer100g.c))C"
    }

    private func grams(_ value: Double) -> Int {
        Int(value.rounded())
    }
}
