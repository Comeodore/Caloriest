import CaloriestShared
import Foundation
import OSLog

@Observable
final nonisolated class QuickAddViewModel {

    enum SaveError: Error, Equatable, LocalizedError {
        case commitFailed(String)

        var errorDescription: String? {
            switch self {
            case let .commitFailed(message):
                "Couldn't save. \(message)"
            }
        }
    }

    private static let logger: Logger = .caloriest(.addFood)

    static let maxKcal = 9999
    static let maxMacroGrams = 999

    let meal: Meal

    var name: String = ""
    var kcal: Int = 0
    var proteinG: Int = 0
    var fatG: Int = 0
    var carbsG: Int = 0
    var saving: Bool = false
    var saveError: SaveError?

    private let foodRepository: FoodRepositoryProtocol
    private let now: () -> Date

    init(
        meal: Meal,
        foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository(),
        now: @escaping () -> Date = { Date() }
    ) {
        self.meal = meal
        self.foodRepository = foodRepository
        self.now = now
        Self.logger.info("[AddFood] QuickAddViewModel.init meal=\(meal.rawValue, privacy: .public)")
    }

    var trimmedName: String {
        name.trimmed
    }

    var canSave: Bool {
        kcal > 0 && name.trimmedNonEmpty != nil
    }

    private var macros: CachedMacros {
        CachedMacros(
            kcal: Double(kcal),
            p: Double(proteinG),
            f: Double(fatG),
            c: Double(carbsG)
        )
    }

    func setKcal(_ value: Int) {
        kcal = min(max(0, value), Self.maxKcal)
    }

    func adjustKcal(by delta: Int) {
        kcal = min(max(0, kcal + delta), Self.maxKcal)
    }

    func setProtein(_ value: Int) {
        proteinG = min(max(0, value), Self.maxMacroGrams)
    }

    func setFat(_ value: Int) {
        fatG = min(max(0, value), Self.maxMacroGrams)
    }

    func setCarbs(_ value: Int) {
        carbsG = min(max(0, value), Self.maxMacroGrams)
    }

    func buildFood() -> Food {
        Food(
            id: nil,
            name: trimmedName,
            brand: nil,
            barcode: nil,
            per100g: macros,
            defaultServingG: 100,
            source: .userCreated,
            isFavorite: nil,
            createdAt: nil,
            updatedAt: nil
        )
    }

    func buildDiaryEntry() -> DiaryEntry {
        let day = CalendarDay(date: now(), timeZone: .current).iso
        return DiaryEntry(
            id: nil,
            day: day,
            meal: meal,
            foodId: nil,
            dishId: nil,
            grams: 100,
            cachedMacros: macros,
            name: trimmedName,
            createdAt: nil,
            updatedAt: nil
        )
    }

    @MainActor
    func commit(uid: String) async -> Bool {
        guard canSave else {
            Self.logger.info("[AddFood] QuickAddViewModel.commit blocked canSave=false meal=\(self.meal.rawValue, privacy: .public)")
            return false
        }
        saving = true
        saveError = nil
        let food = buildFood()
        let entry = buildDiaryEntry()
        Self.logger
            .info(
                "[AddFood] QuickAddViewModel.commit start uid=\(uid, privacy: .private) meal=\(self.meal.rawValue, privacy: .public) kcal=\(self.kcal, privacy: .public) p=\(self.proteinG, privacy: .public) f=\(self.fatG, privacy: .public) c=\(self.carbsG, privacy: .public)"
            )
        do {
            _ = try await foodRepository.materializeAndLog(food: food, diaryEntry: entry, uid: uid)
            saving = false
            Self.logger.notice("[AddFood] QuickAddViewModel.commit success meal=\(self.meal.rawValue, privacy: .public)")
            return true
        } catch {
            saving = false
            saveError = .commitFailed(error.localizedDescription)
            Self.logger.error("[AddFood] QuickAddViewModel.commit failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
