import CaloriestShared
import Foundation
import OSLog

@Observable
final nonisolated class CartCommitViewModel {

    enum CommitError: Error, Equatable, LocalizedError {
        case failed(String)

        var errorDescription: String? {
            switch self {
            case let .failed(message):
                "Couldn't add to the diary. \(message)"
            }
        }
    }

    static let minGrams: Double = 1
    static let softCapGrams: Double = 999

    private static let logger: Logger = .caloriest(.addFood)

    let meal: Meal
    let day: CalendarDay
    private(set) var items: [CartItem]

    var gramsText: [String: String] = [:]
    var saving: Bool = false
    var commitError: CommitError?
    var showsSoftCapToast: Bool = false

    private let foodRepository: FoodRepositoryProtocol

    init(
        items: [CartItem],
        meal: Meal,
        day: CalendarDay,
        foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository()
    ) {
        self.items = items
        self.meal = meal
        self.day = day
        self.foodRepository = foodRepository
        for item in items where !item.isFixedRecipe {
            gramsText[item.id] = MacroFormat.oneDecimal(Self.clampGrams(Double(item.defaultGrams)))
        }
        Self.logger
            .info(
                "[AddFood] CartCommitViewModel.init meal=\(meal.rawValue, privacy: .public) day=\(day.iso, privacy: .public) items=\(items.count, privacy: .public)"
            )
    }

    func grams(for item: CartItem) -> Double? {
        guard let text = gramsText[item.id], let value = Double(text) else { return nil }
        return value
    }

    func scaledMacros(for item: CartItem) -> CachedMacros {
        if item.isFixedRecipe, case let .recipe(dish, _) = item {
            return dish.totals
        }
        guard let grams = grams(for: item), grams > 0 else {
            return CachedMacros.zero
        }
        let factor = grams / 100.0
        let per100 = item.per100g
        return CachedMacros(
            kcal: per100.kcal * factor,
            p: per100.p * factor,
            f: per100.f * factor,
            c: per100.c * factor
        )
    }

    func scaledKcal(for item: CartItem) -> Double {
        scaledMacros(for: item).kcal
    }

    var totalKcal: Double {
        items.reduce(0) { $0 + scaledKcal(for: $1) }
    }

    func currentGrams(for item: CartItem) -> Double {
        grams(for: item) ?? Double(item.defaultGrams)
    }

    func hasCommonServings(for item: CartItem) -> Bool {
        commonServingGrams(for: item) != nil
    }

    func commonServingGrams(for item: CartItem) -> [Double]? {
        guard !item.isFixedRecipe else { return nil }
        let base = Double(item.defaultGrams)
        guard base > 0 else { return nil }
        return [0.5, 1.0, 2.0].map { Self.clampGrams((base * $0).rounded()) }
    }

    func adjustGrams(_ item: CartItem, by delta: Double) {
        setGrams(item, max(Self.minGrams, currentGrams(for: item)) + delta)
    }

    func setGrams(_ item: CartItem, _ value: Double) {
        if value > Self.softCapGrams {
            showsSoftCapToast = true
            Self.logger.info("[AddFood] CartCommitViewModel.softCap requested=\(value, privacy: .public)")
        }
        gramsText[item.id] = MacroFormat.oneDecimal(Self.clampGrams(value))
    }

    func setGramsFromText(_ item: CartItem, _ value: Double) {
        if value > Self.softCapGrams {
            showsSoftCapToast = true
            Self.logger.info("[AddFood] CartCommitViewModel.softCap requested=\(value, privacy: .public)")
            gramsText[item.id] = MacroFormat.oneDecimal(Self.softCapGrams)
        } else {
            gramsText[item.id] = MacroFormat.oneDecimal(max(0, value))
        }
    }

    func setGramsText(_ item: CartItem, raw: String) {
        if let value = Double(raw), value > Self.softCapGrams {
            showsSoftCapToast = true
            Self.logger.info("[AddFood] CartCommitViewModel.softCap requested=\(value, privacy: .public)")
            gramsText[item.id] = MacroFormat.oneDecimal(Self.softCapGrams)
        } else {
            gramsText[item.id] = raw
        }
    }

    func isValid(_ item: CartItem) -> Bool {
        if item.isFixedRecipe { return true }
        guard let grams = grams(for: item) else { return false }
        return grams >= Self.minGrams && grams <= Self.softCapGrams
    }

    var canCommit: Bool {
        !items.isEmpty && items.allSatisfy { isValid($0) }
    }

    func buildCommitItems() -> [CartCommitItem] {
        items.map { item in
            let grams = item.isFixedRecipe ? Double(item.defaultGrams) : (grams(for: item) ?? Double(item.defaultGrams))
            let macros = scaledMacros(for: item)
            return CartCommitItem(
                kind: kind(for: item),
                meal: meal,
                day: day.iso,
                grams: grams,
                cachedMacros: macros,
                per100g: item.per100g,
                name: item.displayName,
                brand: item.brand,
                isLiquid: item.isLiquid,
                emoji: item.emoji,
                imageURL: item.imageURL,
                defaultServingG: defaultServingG(for: item)
            )
        }
    }

    @MainActor
    func commit(uid: String) async -> Bool {
        guard !saving else { return false }
        guard canCommit else {
            Self.logger.info("[AddFood] CartCommitViewModel.commit blocked canCommit=false")
            return false
        }
        saving = true
        commitError = nil
        let commitItems = buildCommitItems()
        Self.logger
            .info(
                "[AddFood] CartCommitViewModel.commit start uid=\(uid, privacy: .private) meal=\(self.meal.rawValue, privacy: .public) items=\(commitItems.count, privacy: .public)"
            )
        do {
            try await foodRepository.commitCart(items: commitItems, uid: uid)
            saving = false
            Self.logger.notice("[AddFood] CartCommitViewModel.commit success items=\(commitItems.count, privacy: .public)")
            return true
        } catch {
            saving = false
            commitError = .failed(error.localizedDescription)
            Self.logger.error("[AddFood] CartCommitViewModel.commit failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private func kind(for item: CartItem) -> CartCommitItem.Kind {
        switch item {
        case let .food(food):
            switch food.provenance {
            case let .ownLibrary(foodId): .ownLibraryFood(foodId: foodId)
            case let .remote(slug, barcode, source): .remoteFood(slug: slug, barcode: barcode, source: source)
            case .custom: .customFood
            }
        case let .recipe(dish, _):
            .dish(dishId: dish.id ?? "")
        }
    }

    private func defaultServingG(for item: CartItem) -> Double? {
        switch item {
        case let .food(food): food.defaultServingG
        case .recipe: nil
        }
    }

    private static func clampGrams(_ value: Double) -> Double {
        min(max(minGrams, value), softCapGrams)
    }
}
