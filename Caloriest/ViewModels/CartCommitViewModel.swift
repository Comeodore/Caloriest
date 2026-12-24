import Foundation
import OSLog

@Observable
final nonisolated class CartCommitViewModel {

    struct PortionEdit {
        let foodIdPath: String
        let grams: Double?
    }

    enum CommitError: Error, Equatable, LocalizedError {
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .failed:
                String(localized: "Nothing was lost. Please try again.")
            }
        }
    }

    static let minGrams = PortionClamp.portion.minGrams
    static let softCapGrams = PortionClamp.portion.cap

    private static let logger: Logger = .caloriest(.addFood)

    let meal: Meal
    let day: CalendarDay
    private(set) var items: [CartItem]

    var gramsText: [String: String] = [:]
    var portionText: [String: String] = [:]
    var saving: Bool = false
    private(set) var committed: Bool = false
    var commitError: CommitError?
    var showsSoftCapToast: Bool = false
    private(set) var committedPortionGrams: [String: Double] = [:]
    private(set) var portionEditedIds: Set<String> = []
    private(set) var portionPersistTask: Task<Void, Never>?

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
            gramsText[item.id] = MacroFormat.oneDecimal(PortionClamp.portion.clamp(item.defaultGrams))
        }
        for item in items {
            guard let seeded = Self.seededPortion(for: item) else { continue }
            portionText[item.id] = MacroFormat.oneDecimal(seeded)
            committedPortionGrams[item.id] = seeded
        }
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
        return item.per100g.scaled(by: grams / 100.0)
    }

    func scaledKcal(for item: CartItem) -> Double {
        scaledMacros(for: item).kcal
    }

    var totalKcal: Double {
        items.reduce(0) { $0 + scaledKcal(for: $1) }
    }

    func currentGrams(for item: CartItem) -> Double {
        grams(for: item) ?? item.defaultGrams
    }

    func step(_ step: AmountStep, _ item: CartItem) {
        setGrams(item, step.next(from: currentGrams(for: item)))
    }

    func setGrams(_ item: CartItem, _ value: Double) {
        if PortionClamp.portion.willSoftCap(value) {
            showsSoftCapToast = true
        }
        gramsText[item.id] = MacroFormat.oneDecimal(PortionClamp.portion.clamp(value))
    }

    func setGramsFromText(_ item: CartItem, _ value: Double) {
        if PortionClamp.portion.willSoftCap(value) {
            showsSoftCapToast = true
            gramsText[item.id] = MacroFormat.oneDecimal(Self.softCapGrams)
        } else {
            gramsText[item.id] = MacroFormat.oneDecimal(max(0, value))
        }
    }

    func setGramsText(_ item: CartItem, raw: String) {
        if let value = Double(raw), PortionClamp.portion.willSoftCap(value) {
            showsSoftCapToast = true
            gramsText[item.id] = MacroFormat.oneDecimal(Self.softCapGrams)
        } else {
            gramsText[item.id] = raw
        }
    }

    func portion(for item: CartItem) -> Double? {
        guard let text = portionText[item.id], let value = Double(text), value > 0 else { return nil }
        return PortionClamp.portion.clamp(value)
    }

    func committedPortion(for item: CartItem) -> Double? {
        committedPortionGrams[item.id]
    }

    func portionEdited(_ item: CartItem) -> Bool {
        portionEditedIds.contains(item.id)
    }

    func setPortionText(_ item: CartItem, raw: String) {
        portionEditedIds.insert(item.id)
        portionText[item.id] = raw
    }

    func commitPortionText(_ item: CartItem) -> Bool {
        guard let text = portionText[item.id], let value = Double(text) else {
            portionText[item.id] = ""
            committedPortionGrams[item.id] = nil
            return false
        }
        if value < Self.minGrams {
            revertPortion(item)
            return true
        }
        let clamped = PortionClamp.portion.clamp(value)
        portionText[item.id] = MacroFormat.oneDecimal(clamped)
        committedPortionGrams[item.id] = clamped
        return clamped != value
    }

    private func revertPortion(_ item: CartItem) {
        let previous = committedPortionGrams[item.id]
        portionText[item.id] = previous.map { MacroFormat.oneDecimal($0) } ?? ""
        if PortionClamp.sameGrams(previous, Self.seededPortion(for: item)) {
            portionEditedIds.remove(item.id)
        }
    }

    private static func seededPortion(for item: CartItem) -> Double? {
        item.portionGrams.map { PortionClamp.portion.clamp($0) }
    }

    func portionChanged(for item: CartItem) -> Bool {
        portionEdited(item) && !PortionClamp.sameGrams(portion(for: item), item.portionGrams)
    }

    func isValid(_ item: CartItem) -> Bool {
        if item.isFixedRecipe { return true }
        guard let grams = grams(for: item) else { return false }
        return grams >= Self.minGrams && grams <= Self.softCapGrams
    }

    var canCommit: Bool {
        !items.isEmpty && items.allSatisfy(isValid)
    }

    var problem: String? {
        let blocked = items.filter { !isValid($0) }
        guard let first = blocked.first else { return nil }
        if blocked.contains(where: { (grams(for: $0) ?? 0) <= 0 }) {
            return items.count == 1 ? String(localized: "Enter an amount") : String(localized: "Enter all amounts")
        }
        return first.isLiquid ? String(localized: "The smallest amount is 1 ml") : String(localized: "The smallest amount is 1 g")
    }

    func buildCommitItems() -> [CartCommitItem] {
        items.map { item in
            let grams = item.isFixedRecipe
                ? PortionClamp.portion.clamp(item.defaultGrams)
                : (grams(for: item) ?? item.defaultGrams)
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
                defaultServingG: defaultServingG(for: item),
                packageG: item.packageGrams
            )
        }
    }

    @MainActor
    func commit(uid: String) async -> Bool {
        guard !saving, !committed else { return false }
        guard canCommit else {
            return false
        }
        saving = true
        commitError = nil
        let commitItems = buildCommitItems()
        do {
            let outcome = try await foodRepository.commitCart(items: commitItems, uid: uid)
            startPortionPersist(reusedFoodIdPaths: outcome.reusedFoodIdPaths, uid: uid)
            saving = false
            committed = true
            return true
        } catch {
            saving = false
            commitError = .failed(error.localizedDescription)
            Self.logger.error("[AddFood] CartCommitViewModel.commit failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    @MainActor
    private func startPortionPersist(reusedFoodIdPaths: [Int: String], uid: String) {
        let edits = portionEdits(reusedFoodIdPaths: reusedFoodIdPaths)
        guard !edits.isEmpty else { return }
        let repository = foodRepository
        portionPersistTask = Task { @MainActor in
            for edit in edits {
                do {
                    try await repository.updateDefaultServing(foodIdPath: edit.foodIdPath, grams: edit.grams, uid: uid)
                } catch {
                    Self.logger
                        .error(
                            "[AddFood] persistPortionEdits failed foodId=\(edit.foodIdPath, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                        )
                }
            }
        }
    }

    private func portionEdits(reusedFoodIdPaths: [Int: String]) -> [PortionEdit] {
        items.enumerated().compactMap { index, item in
            guard portionChanged(for: item) else { return nil }
            guard let foodIdPath = existingFoodIdPath(for: item) ?? reusedFoodIdPaths[index] else { return nil }
            return PortionEdit(foodIdPath: foodIdPath, grams: portion(for: item))
        }
    }

    private func existingFoodIdPath(for item: CartItem) -> String? {
        guard case let .food(food) = item, case let .ownLibrary(foodId) = food.provenance else { return nil }
        return "foods/\(foodId)"
    }

    private func kind(for item: CartItem) -> CartCommitItem.Kind {
        switch item {
        case let .food(food):
            switch food.provenance {
            case let .ownLibrary(foodId): .ownLibraryFood(foodId: foodId)
            case let .remote(slug, barcode): .remoteFood(slug: slug, barcode: barcode, source: food.source)
            }
        case let .recipe(dish, _):
            .dish(dishId: dish.id ?? "")
        }
    }

    private func defaultServingG(for item: CartItem) -> Double? {
        switch item {
        case .food: portion(for: item)
        case .recipe: nil
        }
    }
}
