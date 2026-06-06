import CaloriestShared
import Foundation
import OSLog

@Observable
final nonisolated class PortionViewModel {

    enum CommitError: Error, Equatable, LocalizedError {
        case failed(String)

        var errorDescription: String? {
            switch self {
            case let .failed(message):
                "Couldn't add to the diary. \(message)"
            }
        }
    }

    static let minGrams = 1
    static let maxGrams = 2000

    private static let logger: Logger = .caloriest(.addFood)

    let selected: SelectedFood
    let meal: Meal
    let day: CalendarDay

    var grams: Int
    var saving: Bool = false
    var commitError: CommitError?
    var showsSoftCapToast: Bool = false

    private let diaryRepository: DiaryRepositoryProtocol
    private let foodRepository: FoodRepositoryProtocol

    init(
        selected: SelectedFood,
        meal: Meal,
        day: CalendarDay,
        diaryRepository: DiaryRepositoryProtocol = RepositoryFactory.diaryRepository(),
        foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository()
    ) {
        self.selected = selected
        self.meal = meal
        self.day = day
        self.diaryRepository = diaryRepository
        self.foodRepository = foodRepository
        grams = Self.clampGrams(Int((selected.defaultServingG ?? 100).rounded()))
        Self.logger
            .info(
                "[AddFood] PortionViewModel.init meal=\(meal.rawValue, privacy: .public) day=\(day.iso, privacy: .public) grams=\(self.grams, privacy: .public)"
            )
    }

    var hasCommonServings: Bool {
        (selected.defaultServingG ?? 0) > 0
    }

    var commonServingGrams: [Int] {
        guard let base = selected.defaultServingG, base > 0 else { return [] }
        return [0.5, 1.0, 2.0]
            .map { Self.clampGrams(Int((base * $0).rounded())) }
    }

    var canCommit: Bool {
        grams >= Self.minGrams
    }

    var computedMacros: CachedMacros {
        let factor = Double(grams) / 100.0
        return CachedMacros(
            kcal: selected.per100g.kcal * factor,
            p: selected.per100g.p * factor,
            f: selected.per100g.f * factor,
            c: selected.per100g.c * factor
        )
    }

    func adjustGrams(by delta: Int) {
        setGrams(max(Self.minGrams, grams) + delta)
    }

    func setGrams(_ value: Int) {
        let clamped = Self.clampGrams(value)
        if value > Self.maxGrams {
            showsSoftCapToast = true
            Self.logger.info("[AddFood] PortionViewModel.softCap requested=\(value, privacy: .public)")
        }
        grams = clamped
    }

    func setGramsFromText(_ value: Int) {
        if value > Self.maxGrams {
            showsSoftCapToast = true
            Self.logger.info("[AddFood] PortionViewModel.softCap requested=\(value, privacy: .public)")
            grams = Self.maxGrams
        } else {
            grams = max(0, value)
        }
    }

    @MainActor
    func commit(uid: String) async -> Bool {
        guard !saving else { return false }
        saving = true
        commitError = nil
        let dayIso = day.iso
        let macros = computedMacros
        Self.logger
            .info(
                "[AddFood] PortionViewModel.commit start uid=\(uid, privacy: .private) meal=\(self.meal.rawValue, privacy: .public) day=\(dayIso, privacy: .public) grams=\(self.grams, privacy: .public)"
            )
        do {
            switch selected.provenance {
            case let .ownLibrary(foodId):
                let entry = DiaryEntry(
                    id: nil,
                    day: dayIso,
                    meal: meal,
                    foodId: "foods/\(foodId)",
                    dishId: nil,
                    grams: Double(grams),
                    cachedMacros: macros,
                    name: selected.name,
                    brand: selected.brand,
                    createdAt: nil,
                    updatedAt: nil
                )
                try await diaryRepository.addEntry(entry, uid: uid)
            case let .remote(slug, barcode):
                try await commitRemote(slug: slug, barcode: barcode, day: dayIso, macros: macros, uid: uid)
            }
            saving = false
            Self.logger.notice("[AddFood] PortionViewModel.commit success meal=\(self.meal.rawValue, privacy: .public)")
            return true
        } catch {
            saving = false
            commitError = .failed(error.localizedDescription)
            Self.logger.error("[AddFood] PortionViewModel.commit failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private func commitRemote(
        slug: String,
        barcode: String?,
        day: String,
        macros: CachedMacros,
        uid: String
    ) async throws {
        let reusableFoodId = try await existingFoodId(forBarcode: barcode, uid: uid)
        if let foodId = reusableFoodId {
            Self.logger.info("[AddFood] PortionViewModel.commit remote reusing foodId=\(foodId, privacy: .private)")
            let entry = DiaryEntry(
                id: nil,
                day: day,
                meal: meal,
                foodId: "foods/\(foodId)",
                dishId: nil,
                grams: Double(grams),
                cachedMacros: macros,
                name: selected.name,
                brand: selected.brand,
                createdAt: nil,
                updatedAt: nil
            )
            try await diaryRepository.addEntry(entry, uid: uid)
            return
        }

        let food = Food(
            id: nil,
            name: selected.name,
            brand: selected.brand,
            barcode: barcode,
            per100g: selected.per100g,
            defaultServingG: selected.defaultServingG ?? Double(grams),
            source: .tkProxy,
            isFavorite: nil,
            createdAt: nil,
            updatedAt: nil
        )
        let entry = DiaryEntry(
            id: nil,
            day: day,
            meal: meal,
            foodId: nil,
            dishId: nil,
            grams: Double(grams),
            cachedMacros: macros,
            name: selected.name,
            brand: selected.brand,
            createdAt: nil,
            updatedAt: nil
        )
        _ = slug
        _ = try await foodRepository.materializeAndLog(food: food, diaryEntry: entry, uid: uid)
    }

    private func existingFoodId(forBarcode barcode: String?, uid: String) async throws -> String? {
        guard let barcode else { return nil }
        let existing = try await foodRepository.findByBarcode(barcode, uid: uid)
        return existing?.id
    }

    private static func clampGrams(_ value: Int) -> Int {
        min(max(minGrams, value), maxGrams)
    }
}
