import SwiftUI

struct FoodRowDisplay: View {

    let name: String
    let brand: String?
    let kcalPer100g: Double?
    let servingText: String
    let foodId: String?
    let emoji: String?
    let onTap: () -> Void

    init(
        name: String,
        brand: String? = nil,
        kcalPer100g: Double? = nil,
        servingText: String = "100 g",
        foodId: String? = nil,
        emoji: String? = nil,
        onTap: @escaping () -> Void
    ) {
        self.name = name
        self.brand = brand
        self.kcalPer100g = kcalPer100g
        self.servingText = servingText
        self.foodId = foodId
        self.emoji = emoji
        self.onTap = onTap
    }

    var body: some View {
        Button(action: onTap) {
            rowContent
        }
        .buttonStyle(.plain)
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 10) {
            FoodEmojiChip(emoji: emoji, foodId: foodId, name: name, size: 36, radius: 9)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(subtitle)
                    .font(AppFont.caption1.monospacedDigit())
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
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

    private var subtitle: String {
        let trimmedBrand = brand?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmedBrand, !trimmedBrand.isEmpty {
            return "\(trimmedBrand) · \(servingText)"
        }
        return servingText
    }
}
