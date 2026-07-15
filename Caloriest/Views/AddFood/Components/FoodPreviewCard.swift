import SwiftUI

struct FoodPreviewCard: View {

    let food: Food

    private static let width: CGFloat = 300

    var body: some View {
        Group {
            if let url = resolvedImageURL {
                heroLayout(url)
            } else {
                compactLayout
            }
        }
        .background(AppColor.bgElevated)
    }

    private func heroLayout(_ url: URL) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            FoodImageView(url: url, inset: 24, radius: 0, variant: .hero) {
                fallbackFill
            }
            .frame(width: Self.width, height: Self.width)
            textBlock
                .padding(16)
        }
        .frame(width: Self.width, alignment: .leading)
    }

    private var compactLayout: some View {
        HStack(alignment: .center, spacing: 12) {
            FoodEmojiChip(emoji: food.emoji, size: 64, radius: 14)
            textBlock
        }
        .padding(16)
        .frame(width: Self.width, alignment: .leading)
    }

    private var textBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(food.name)
                .font(AppFont.rowTitle)
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(AppFont.caption1.monospacedDigit())
                .foregroundStyle(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var fallbackFill: some View {
        ZStack {
            AppColor.photoChipBackground
            if let glyph = trimmedEmoji {
                Text(glyph)
                    .font(.system(size: 96))
            } else {
                Image(systemName: "fork.knife")
                    .font(.system(size: 64, weight: .medium))
                    .foregroundStyle(AppColor.accentCarbs)
            }
        }
    }

    private var trimmedEmoji: String? {
        guard let emoji = food.emoji else { return nil }
        let cleaned = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    private var subtitle: String {
        let serving = "100 \(MacroFormat.unitShort(isLiquid: food.isLiquid ?? false))"
        return "\(serving.withBrandPrefix(food.brand)) · \(KcalFormat.plain(food.per100g.kcal)) kcal"
    }

    private var resolvedImageURL: URL? {
        guard let imageURL = food.imageURL else { return nil }
        let cleaned = imageURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return URL(string: cleaned)
    }
}
