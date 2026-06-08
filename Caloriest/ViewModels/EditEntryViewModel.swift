import CaloriestShared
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

    static let minGrams = 1
    static let maxGrams = 2000

    private static let logger: Logger = .caloriest(.diary)

    let entryId: String
    let foodId: String?
    let originalName: String
    let originalBrand: String?
    let per100g: CachedMacros
    let isLiquid: Bool

    var grams: Int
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
        let originalGrams = Int(entry.grams.rounded())
        grams = Self.clampGrams(originalGrams)
        name = entry.name ?? ""
        brand = entry.brand ?? ""
        per100g = Self.recoverPer100g(from: entry)
        isLiquid = entry.isLiquid ?? false
        self.diaryRepository = diaryRepository
        self.foodRepository = foodRepository
        Self.logger
            .info(
                "[Diary] EditEntryViewModel.init id=\(self.entryId, privacy: .private) grams=\(self.grams, privacy: .public)"
            )
    }

    var canSave: Bool {
        grams >= Self.minGrams && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var computedMacros: CachedMacros {
        let factor = Double(grams) / 100.0
        return CachedMacros(
            kcal: per100g.kcal * factor,
            p: per100g.p * factor,
            f: per100g.f * factor,
            c: per100g.c * factor
        )
    }

    func adjustGrams(by delta: Int) {
        setGrams(max(Self.minGrams, grams) + delta)
    }

    func setGrams(_ value: Int) {
        let clamped = Self.clampGrams(value)
        if value > Self.maxGrams {
            showsSoftCapToast = true
            Self.logger.info("[Diary] EditEntryViewModel.softCap requested=\(value, privacy: .public)")
        }
        grams = clamped
    }

    func setGramsFromText(_ value: Int) {
        if value > Self.maxGrams {
            showsSoftCapToast = true
            Self.logger.info("[Diary] EditEntryViewModel.softCap requested=\(value, privacy: .public)")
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
        Self.logger
            .info(
                "[Diary] EditEntryViewModel.commit start uid=\(uid, privacy: .private) id=\(self.entryId, privacy: .private) grams=\(self.grams, privacy: .public) nameChanged=\(nameChanged, privacy: .public) brandChanged=\(brandChanged, privacy: .public)"
            )
        do {
            try await diaryRepository.updateEntry(
                id: entryId,
                grams: Double(grams),
                cachedMacros: macros,
                name: trimmedName,
                brand: brandValue,
                uid: uid
            )
            if identityChanged, let foodId, !foodId.isEmpty {
                Self.logger
                    .info("[Diary] EditEntryViewModel.commit propagating identity edit foodId=\(foodId, privacy: .private)")
                try await foodRepository.applyIdentityEdit(
                    foodIdPath: foodId,
                    name: trimmedName,
                    brand: brandValue,
                    uid: uid
                )
            }
            saving = false
            Self.logger.notice("[Diary] EditEntryViewModel.commit success id=\(self.entryId, privacy: .private)")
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
        let factor = 100.0 / entry.grams
        return CachedMacros(
            kcal: entry.cachedMacros.kcal * factor,
            p: entry.cachedMacros.p * factor,
            f: entry.cachedMacros.f * factor,
            c: entry.cachedMacros.c * factor
        )
    }

    private static func clampGrams(_ value: Int) -> Int {
        min(max(minGrams, value), maxGrams)
    }
}
