import Foundation
import OSLog

@Observable
final nonisolated class EditEntryViewModel {

    enum SaveError: Error, Equatable, LocalizedError {
        case failed(String)

        var errorDescription: String? {
            switch self {
            case let .failed(message):
                "Couldn't save the changes. \(message)"
            }
        }
    }

    static let minGrams = PortionClamp.portion.minGrams
    static let maxGrams = PortionClamp.portion.cap

    private static let logger: Logger = .caloriest(.diary)

    let entryId: String
    let foodId: String?
    let originalName: String
    let originalBrand: String?
    let per100g: CachedMacros
    let isLiquid: Bool

    var grams: Double
    var name: String
    var brand: String
    var saving: Bool = false
    var saveError: SaveError?
    var showsSoftCapToast: Bool = false

    private let diaryRepository: DiaryRepositoryProtocol
    private let foodRepository: FoodRepositoryProtocol

    init(
        entry: DiaryEntry,
        diaryRepository: DiaryRepositoryProtocol = RepositoryFactory.diaryRepository(),
        foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository()
    ) {
        entryId = entry.id ?? ""
        foodId = entry.foodId
        originalName = entry.name ?? ""
        originalBrand = entry.brand
        grams = PortionClamp.portion.clamp(entry.grams)
        name = entry.name ?? ""
        brand = entry.brand ?? ""
        per100g = Self.recoverPer100g(from: entry)
        isLiquid = entry.isLiquid ?? false
        self.diaryRepository = diaryRepository
        self.foodRepository = foodRepository
    }

    var canSave: Bool {
        grams >= Self.minGrams && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var computedMacros: CachedMacros {
        per100g.scaled(by: grams / 100.0)
    }

    func adjustGrams(by delta: Double) {
        setGrams(max(Self.minGrams, grams) + delta)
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

    private static func recoverPer100g(from entry: DiaryEntry) -> CachedMacros {
        guard entry.grams > 0 else { return entry.cachedMacros }
        return entry.cachedMacros.scaled(by: 100.0 / entry.grams)
    }
}
