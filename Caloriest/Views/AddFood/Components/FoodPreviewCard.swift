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

    @AppStorage(NutritionBasis.storageKey) private var storedBasis: NutritionBasis = .per100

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
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: effectiveBasis)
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
            if let displayedMacros, displayedMacros.p + displayedMacros.f + displayedMacros.c > 0 {
                HairlineSeparator(color: AppColor.separator)
                macrosRow(displayedMacros)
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
                .contentTransition(.opacity)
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
                .contentTransition(.numericText())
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
        let head = displayedServing.withBrandPrefix(brand)
        guard let displayedKcal else { return head }
        return "\(head) · \(KcalFormat.plain(displayedKcal)) kcal"
    }

    private var switchablePortion: Double? {
        NutritionBasis.switchablePortion(portionGrams)
    }

    private var effectiveBasis: NutritionBasis {
        switchablePortion == nil ? .per100 : storedBasis
    }

    private var displayedServing: String {
        guard effectiveBasis == .perPortion, let switchablePortion else {
            return NutritionBasis.amountLabel(grams: 100, isLiquid: isLiquid)
        }
        return "Portion \(NutritionBasis.amountLabel(grams: switchablePortion, isLiquid: isLiquid))"
    }

    private var displayedKcal: Double? {
        switch effectiveBasis {
        case .per100:
            kcal
        case .perPortion:
            NutritionBasis.perPortionKcal(per100Kcal: kcal, portionGrams: switchablePortion)
        }
    }

    private var displayedMacros: CachedMacros? {
        switch effectiveBasis {
        case .per100:
            macros
        case .perPortion:
            NutritionBasis.perPortionMacros(per100: macros, portionGrams: switchablePortion)
        }
    }

    private var resolvedImageURL: URL? {
        guard let imageURL else { return nil }
        let cleaned = imageURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return URL(string: cleaned)
    }
}
