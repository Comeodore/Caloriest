import SwiftUI

struct FoodRowDisplay: View {

    struct Subtitle {
        let leadingNumber: Int?
        let macroLine: String?
    }

    let name: String
    let brand: String?
    let kcalPer100g: Double?
    let proteinPer100g: Double?
    let foodId: String?
    let onTap: () -> Void

    init(
        name: String,
        brand: String? = nil,
        kcalPer100g: Double? = nil,
        proteinPer100g: Double? = nil,
        foodId: String? = nil,
        onTap: @escaping () -> Void
    ) {
        self.name = name
        self.brand = brand
        self.kcalPer100g = kcalPer100g
        self.proteinPer100g = proteinPer100g
        self.foodId = foodId
        self.onTap = onTap
    }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 12) {
                FoodThumb(foodId: foodId, name: name, size: 48, radius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.system(size: 15, weight: .semibold, design: .default))
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let subtitle = subtitleText {
                        Text(subtitle)
                            .font(.system(size: 12, weight: .regular, design: .default).monospacedDigit())
                            .foregroundStyle(AppColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let kcalPer100g {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(Int(kcalPer100g.rounded()))")
                            .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                            .kerning(-0.4)
                            .foregroundStyle(AppColor.textPrimary)
                        Text("kcal")
                            .font(.system(size: 10, weight: .medium, design: .default))
                            .foregroundStyle(AppColor.textSecondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var subtitleText: String? {
        var parts: [String] = []
        if let brand, !brand.isEmpty { parts.append(brand) }
        if let proteinPer100g, proteinPer100g > 0 {
            parts.append("\(Int(proteinPer100g.rounded())) g P / 100 g")
        } else if brand == nil || brand?.isEmpty == true {
            parts.append("per 100 g")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
