import SwiftUI

struct FoodPreviewCard: View {

    let name: String
    let brand: String?
    let isLiquid: Bool
    let emoji: String?
    let imageURL: String?
    let kcal: Double?
    let macros: CachedMacros?
    let portionGrams: Double?

    private static let width: CGFloat = 300

    init(food: Food) {
        name = food.name
        brand = food.brand
        isLiquid = food.isLiquid ?? false
        emoji = food.emoji
        imageURL = food.imageURL
        kcal = food.per100g.kcal
        macros = food.per100g
        portionGrams = food.defaultServingG
    }

    init?(cartItem: CartItem) {
        guard case .food = cartItem else { return nil }
        name = cartItem.displayName
        brand = cartItem.brand
        isLiquid = cartItem.isLiquid
        emoji = cartItem.emoji
        imageURL = cartItem.imageURL
        kcal = cartItem.per100g.kcal
        macros = cartItem.per100g
        portionGrams = cartItem.portionGrams
    }

    init(hit: FoodSearchHit, macrosOverride: CachedMacros? = nil) {
        name = hit.name
        brand = hit.brand
        isLiquid = hit.isLiquid ?? false
        emoji = nil
        imageURL = hit.imageURL
        kcal = hit.kcal100
        macros = macrosOverride ?? Self.hitMacros(hit)
        portionGrams = hit.defaultServingG
    }

    init(entry: DiaryEntry, resolvedFood: Food? = nil) {
        let per100g = Self.entryMacros(entry)
        name = entry.name ?? "Untitled food"
        brand = entry.brand
        isLiquid = entry.isLiquid ?? false
        emoji = entry.emoji
        imageURL = entry.imageURL
        kcal = per100g?.kcal
        macros = per100g
        portionGrams = resolvedFood?.defaultServingG
    }

    static func entryMacros(_ entry: DiaryEntry) -> CachedMacros? {
        guard entry.grams > 0 else { return nil }
        return entry.cachedMacros.scaled(by: 100.0 / entry.grams)
    }

    static func hitMacros(_ hit: FoodSearchHit) -> CachedMacros? {
        guard let protein = hit.protein100, let fat = hit.fat100, let carbs = hit.carbs100 else {
            return nil
        }
        return CachedMacros(kcal: hit.kcal100 ?? 0, p: protein, f: fat, c: carbs)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let url = resolvedImageURL {
                FoodImageView(url: url, inset: 24, radius: 0, variant: .hero) {
                    fallbackFill
                }
                .frame(width: Self.width, height: Self.width)
            }
            infoBlock
                .padding(16)
        }
        .frame(width: Self.width, alignment: .leading)
        .background(AppColor.bgElevated)
    }

    private var infoBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            if resolvedImageURL == nil {
                HStack(alignment: .center, spacing: 12) {
                    FoodEmojiChip(emoji: emoji, size: 64, radius: 14)
                    textBlock
                }
            } else {
                textBlock
            }
            if let macros, macros.p + macros.f + macros.c > 0 {
                HairlineSeparator(color: AppColor.separator)
                macrosRow(macros)
            }
        }
    }

    private var textBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name)
                .font(AppFont.rowTitle)
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(AppFont.caption1.monospacedDigit())
                .foregroundStyle(AppColor.textSecondary)
            if let portionLine {
                Text(portionLine)
                    .font(AppFont.caption1.monospacedDigit())
                    .foregroundStyle(AppColor.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func macrosRow(_ macros: CachedMacros) -> some View {
        HStack(spacing: 0) {
            macroColumn(tint: AppColor.accentProtein, label: "Protein", value: macros.p)
            macroColumn(tint: AppColor.accentFat, label: "Fat", value: macros.f)
            macroColumn(tint: AppColor.accentCarbs, label: "Carbs", value: macros.c)
        }
    }

    private func macroColumn(tint: Color, label: String, value: Double) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                Text(label)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
            }
            Text("\(MacroFormat.grams(value)) g")
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
        }
        .frame(maxWidth: .infinity)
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
        guard let emoji else { return nil }
        let cleaned = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    private var subtitle: String {
        let serving = "100 \(MacroFormat.unitShort(isLiquid: isLiquid))"
        let head = serving.withBrandPrefix(brand)
        guard let kcal else { return head }
        return "\(head) · \(KcalFormat.plain(kcal)) kcal"
    }

    private var portionLine: String? {
        guard let portionGrams, portionGrams > 0 else { return nil }
        return "Portion · \(MacroFormat.oneDecimal(portionGrams)) \(MacroFormat.unitShort(isLiquid: isLiquid))"
    }

    private var resolvedImageURL: URL? {
        guard let imageURL else { return nil }
        let cleaned = imageURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return URL(string: cleaned)
    }
}
