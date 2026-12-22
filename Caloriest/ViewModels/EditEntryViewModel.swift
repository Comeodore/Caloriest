import Foundation
import OSLog

@Observable
final nonisolated class EditEntryViewModel {

    enum SaveError: Error, Equatable, LocalizedError {
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .failed:
                String(localized: "Nothing was lost. Please try again.")
            }
        }
    }

    enum PortionLoad {
        case loading
        case ready
        case unavailable
    }

    static let minGrams = PortionClamp.portion.minGrams
    static let maxGrams = PortionClamp.portion.cap

    private static let logger: Logger = .caloriest(.diary)

    let entryId: String
    let foodId: String?
    let originalMeal: Meal
    private(set) var originalName: String
    private(set) var originalBrand: String?
    private(set) var per100g: CachedMacros
    private(set) var isLiquid: Bool
    private(set) var product: Food?

    var meal: Meal
    var grams: Double
    var name: String
    var brand: String
    var portionText: String = ""
    var saving: Bool = false
    var saveError: SaveError?
    var showsSoftCapToast: Bool = false
    private(set) var portionLoad: PortionLoad
    private(set) var committedPortion: Double?
    private(set) var packageGrams: Double?
    private(set) var portionPersistTask: Task<Void, Never>?

    private let diaryRepository: DiaryRepositoryProtocol
    private let foodRepository: FoodRepositoryProtocol
    private let originalGrams: Double
    private var originalMacros: CachedMacros
    private var originalPortion: Double?
    private var portionEdited = false

    init(
        entry: DiaryEntry,
        diaryRepository: DiaryRepositoryProtocol = RepositoryFactory.diaryRepository(),
        foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository()
    ) {
        entryId = entry.id ?? ""
        foodId = entry.foodId
        originalName = entry.name ?? ""
        originalBrand = entry.brand
        originalMeal = entry.meal
        originalGrams = entry.grams
        originalMacros = entry.cachedMacros
        meal = entry.meal
        grams = entry.grams
        name = entry.name ?? ""
        brand = entry.brand ?? ""
        per100g = Self.recoverPer100g(from: entry)
        isLiquid = entry.isLiquid ?? false
        portionLoad = entry.foodId?.isEmpty == false ? .loading : .unavailable
        self.diaryRepository = diaryRepository
        self.foodRepository = foodRepository
    }

    var canSave: Bool {
        hasAmount && hasName
    }

    var hasAmount: Bool {
        grams >= Self.minGrams || grams == originalGrams
    }

    var hasName: Bool {
        name.trimmedNonEmpty != nil
    }

    var problem: String? {
        if !hasAmount {
            guard grams > 0 else { return String(localized: "Enter an amount") }
            return isLiquid ? String(localized: "The smallest amount is 1 ml") : String(localized: "The smallest amount is 1 g")
        }
        return hasName ? nil : String(localized: "Enter a name")
    }

    var hasUnsavedWork: Bool {
        grams != originalGrams
            || meal != originalMeal
            || name != originalName
            || brand != originalBrand ?? ""
            || portionChanged
    }

    var isProduct: Bool {
        foodId?.isEmpty == false
    }

    var computedMacros: CachedMacros {
        grams == originalGrams ? originalMacros : per100g.scaled(by: grams / 100.0)
    }

    var showsPortionControls: Bool {
        portionLoad == .ready
    }

    var resolvedPortion: Double? {
        guard let value = Double(portionText), value > 0 else { return nil }
        return PortionClamp.portion.clamp(value)
    }

    var portionChanged: Bool {
        portionEdited && portionLoad == .ready && !PortionClamp.sameGrams(resolvedPortion, originalPortion)
    }

    func step(_ step: AmountStep) {
        setGrams(step.next(from: grams))
    }

    func setGrams(_ value: Double) {
        if PortionClamp.portion.willSoftCap(value) {
            showsSoftCapToast = true
        }
        grams = PortionClamp.portion.clamp(value)
    }

    func setGramsFromText(_ value: Double) {
        if PortionClamp.portion.willSoftCap(value) {
            showsSoftCapToast = true
            grams = Self.maxGrams
        } else {
            grams = max(0, value)
        }
    }

    func setPortionText(_ raw: String) {
        portionEdited = true
        portionText = raw
    }

    func commitPortionText() -> Bool {
        guard let value = Double(portionText) else {
            portionText = ""
            committedPortion = nil
            return false
        }
        if value < Self.minGrams {
            revertPortion()
            return true
        }
        let clamped = PortionClamp.portion.clamp(value)
        portionText = MacroFormat.oneDecimal(clamped)
        committedPortion = clamped
        return clamped != value
    }

    @MainActor
    func loadPortion(uid: String) async {
        guard let foodId, !foodId.isEmpty, portionLoad == .loading else { return }
        do {
            guard let food = try await foodRepository.fetchFood(foodIdPath: foodId, uid: uid) else {
                portionLoad = .unavailable
                return
            }
            let serving = food.defaultServingG.flatMap { $0 > 0 ? $0 : nil }
            originalPortion = serving
            packageGrams = food.packageG.flatMap { $0 > 0 ? $0 : nil }
            product = food
            if !portionEdited, let serving {
                let clamped = PortionClamp.portion.clamp(serving)
                portionText = MacroFormat.oneDecimal(clamped)
                committedPortion = clamped
            }
            portionLoad = .ready
        } catch is CancellationError {
            return
        } catch {
            Self.logger
                .error(
                    "[Diary] loadPortion failed foodId=\(foodId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            portionLoad = .unavailable
        }
    }

    func adopt(_ saved: SavedProduct) {
        let food = saved.food
        product = food
        if name == originalName { name = food.name }
        if brand == originalBrand ?? "" { brand = food.brand ?? "" }
        originalName = food.name
        originalBrand = food.brand
        if saved.updatedPastEntries {
            per100g = food.per100g
            originalMacros = food.per100g.scaled(by: originalGrams / 100)
            isLiquid = food.isLiquid ?? false
        }
        guard !portionEdited else { return }
        originalPortion = food.defaultServingG.flatMap { $0 > 0 ? $0 : nil }
        committedPortion = seededPortion
        portionText = committedPortion.map { MacroFormat.oneDecimal($0) } ?? ""
    }

    @MainActor
    func commit(uid: String) async -> Bool {
        guard !saving, canSave, !entryId.isEmpty else { return false }
        saving = true
        saveError = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let brandValue = trimmedBrand.isEmpty ? nil : trimmedBrand
        let macros = computedMacros
        let nameChanged = trimmedName != originalName
        let brandChanged = brandValue != (originalBrand?.isEmpty == true ? nil : originalBrand)
        let identityChanged = nameChanged || brandChanged
        do {
            try await diaryRepository.updateEntry(
                id: entryId,
                meal: meal,
                grams: grams,
                cachedMacros: macros,
                name: trimmedName,
                brand: brandValue,
                uid: uid
            )
            if identityChanged, let foodId, !foodId.isEmpty {
                try await foodRepository.applyIdentityEdit(
                    foodIdPath: foodId,
                    name: trimmedName,
                    brand: brandValue,
                    uid: uid
                )
            }
            startPortionPersist(uid: uid)
            saving = false
            return true
        } catch {
            saving = false
            saveError = .failed(error.localizedDescription)
            Self.logger
                .error(
                    "[Diary] EditEntryViewModel.commit failed id=\(self.entryId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            return false
        }
    }

    private func revertPortion() {
        portionText = committedPortion.map { MacroFormat.oneDecimal($0) } ?? ""
        if PortionClamp.sameGrams(committedPortion, seededPortion) {
            portionEdited = false
        }
    }

    private var seededPortion: Double? {
        originalPortion.map { PortionClamp.portion.clamp($0) }
    }

    @MainActor
    private func startPortionPersist(uid: String) {
        guard portionChanged, let foodId, !foodId.isEmpty else { return }
        let repository = foodRepository
        let grams = resolvedPortion
        portionPersistTask = Task { @MainActor in
            do {
                try await repository.updateDefaultServing(foodIdPath: foodId, grams: grams, uid: uid)
            } catch {
                Self.logger
                    .error(
                        "[Diary] persistPortionEdit failed foodId=\(foodId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                    )
            }
        }
    }

    private static func recoverPer100g(from entry: DiaryEntry) -> CachedMacros {
        guard entry.grams > 0 else { return entry.cachedMacros }
        return entry.cachedMacros.scaled(by: 100.0 / entry.grams)
    }
}
