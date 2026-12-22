import SwiftUI

struct FoodPreviewCard: View {

    struct Eaten {
        let label: String
        let macros: CachedMacros
    }

    let name: String
    let brand: String?
    let isLiquid: Bool
    let emoji: String?
    let imageURL: String?
    let kcal: Double?
    let macros: CachedMacros?
    let portionGrams: Double?
    var eaten: Eaten?
    var chosenBasis: NutritionBasis?
    var isEstimate = false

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
        isEstimate = food.source == .gemini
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
        isEstimate = cartItem.isEstimate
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

    init(entry: DiaryEntry, eatenLabel: String? = nil, resolvedFood: Food? = nil, basis: NutritionBasis = .eaten) {
        let per100g = Self.entryMacros(entry)
        name = entry.name ?? String(localized: "Untitled food")
        brand = entry.brand
        isLiquid = entry.isLiquid ?? false
        emoji = entry.emoji
        imageURL = entry.imageURL
        kcal = per100g?.kcal
        macros = per100g
        portionGrams = resolvedFood?.defaultServingG
        chosenBasis = basis
        guard entry.grams > 0 else { return }
        eaten = Eaten(
            label: eatenLabel ?? NutritionBasis.amountLabel(grams: entry.grams, isLiquid: entry.isLiquid ?? false),
            macros: entry.cachedMacros
        )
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
            if let displayedMacros, displayedMacros != .zero {
                HairlineSeparator(color: AppColor.separator)
                MacroColumns(macros: displayedMacros)
            }
        }
    }

    private var textBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            if isEstimate {
                GeminiEstimateLabel()
            }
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
        return "\(head) · \(Quantity.kcal(displayedKcal))"
    }

    private var switchablePortion: Double? {
        NutritionBasis.switchablePortion(portionGrams)
    }

    private var effectiveBasis: NutritionBasis {
        let basis = chosenBasis ?? storedBasis
        let isAvailable = switch basis {
        case .eaten: eaten != nil
        case .per100: true
        case .perPortion: switchablePortion != nil
        }
        guard !isAvailable else { return basis }
        return eaten == nil ? .per100 : .eaten
    }

    var displayedServing: String {
        switch effectiveBasis {
        case .eaten:
            return eaten?.label ?? ""
        case .per100:
            return NutritionBasis.amountLabel(grams: 100, isLiquid: isLiquid)
        case .perPortion:
            let amount = NutritionBasis.amountLabel(grams: switchablePortion ?? 0, isLiquid: isLiquid)
            return String(localized: "Serving \(amount)")
        }
    }

    var displayedKcal: Double? {
        switch effectiveBasis {
        case .eaten:
            eaten?.macros.kcal
        case .per100:
            kcal
        case .perPortion:
            NutritionBasis.perPortionKcal(per100Kcal: kcal, portionGrams: switchablePortion)
        }
    }

    private var displayedMacros: CachedMacros? {
        switch effectiveBasis {
        case .eaten:
            eaten?.macros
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
