import Foundation
import OSLog

@Observable
final nonisolated class DailyTargetEditorViewModel {

    enum Mode: Equatable {
        case auto
        case custom
    }

    private static let logger: Logger = .caloriest(.profile)
    static let maxKcal = NutritionLimits.dailyTargetKcal

    private let repository: ProfileRepositoryProtocol

    var mode: Mode
    var targetKcal: Int
    var protein: Double
    var fat: Double
    var carbs: Double
    var macroSplit: MacroSplit

    let maintenanceKcal: Int?
    let sex: Sex
    private let isManual: Bool
    private let initial: DayTarget
    private let calculated: DayTarget?
    private var returnedToCalculated: Bool = false
    var floorClamped: Bool = false
    private(set) var raisedToFloor: Bool = false
    var saving: Bool = false
    var saveFailed: Bool = false

    init(
        sex: Sex,
        macroSplit: MacroSplit,
        initialKcal: Int,
        initialMacrosG: MacroTargetsG?,
        maintenanceKcal: Int?,
        calculatedKcal: Int? = nil,
        isManual: Bool = false,
        repository: ProfileRepositoryProtocol = ProfileRepository()
    ) {
        let clampedKcal = min(max(initialKcal, 0), Self.maxKcal)
        self.repository = repository
        self.sex = sex
        self.maintenanceKcal = maintenanceKcal
        self.targetKcal = clampedKcal

        let macros = initialMacrosG
            .map { MacroGrams(protein: $0.protein, fat: $0.fat, carbs: $0.carbs) }
            ?? MacroGrams.from(dailyKcal: Double(clampedKcal), split: macroSplit)
        self.protein = macros.protein
        self.fat = macros.fat
        self.carbs = macros.carbs
        let initial = DayTarget(kcal: clampedKcal, macros: macros)
        self.initial = initial
        self.isManual = isManual
        self.calculated = isManual ? calculatedKcal.map(DayTarget.calculated) : initial

        if let initialMacrosG {
            self.mode = .custom
            self.macroSplit = MacroMath.split(
                fromGramsProtein: initialMacrosG.protein,
                fat: initialMacrosG.fat,
                carbs: initialMacrosG.carbs
            ) ?? macroSplit
        } else {
            self.mode = .auto
            self.macroSplit = macroSplit
        }
    }

    private var current: DayTarget {
        DayTarget(kcal: targetKcal, macros: MacroGrams(protein: protein, fat: fat, carbs: carbs))
    }

    var isCalculated: Bool {
        guard !isManual || returnedToCalculated, let calculated else { return false }
        return current.isSame(as: calculated)
    }

    var calculatedKcalOnOffer: Int? {
        isCalculated ? nil : calculated?.kcal
    }

    var isTooLarge: Bool {
        targetKcal > Self.maxKcal || macrosAreTooLarge
    }

    var macrosAreTooLarge: Bool {
        (max(protein, fat, carbs) * 10).rounded() / 10 > NutritionLimits.customMacroGrams
    }

    var floorKcal: Int {
        if let maintenanceKcal {
            return KcalFloor.effective(for: sex, tdee: Double(maintenanceKcal))
        }
        return KcalFloor.nhlbi(for: sex)
    }

    var maintenanceDelta: Int? {
        guard let maintenanceKcal else { return nil }
        return targetKcal - maintenanceKcal
    }

    var maintenanceProgress: Double? {
        guard let maintenanceKcal, maintenanceKcal > 0 else { return nil }
        return min(max(Double(targetKcal) / Double(maintenanceKcal), 0), 1.25)
    }

    var fromMacrosKcal: Int {
        Int(MacroMath.kcal(protein: protein, fat: fat, carbs: carbs).rounded())
    }

    var totalMacroKcal: Double {
        MacroMath.kcal(protein: protein, fat: fat, carbs: carbs)
    }

    var proteinKcal: Int {
        Int((4.0 * protein).rounded())
    }

    var fatKcal: Int {
        Int((9.0 * fat).rounded())
    }

    var carbsKcal: Int {
        Int((4.0 * carbs).rounded())
    }

    var proteinShare: Double {
        share(of: 4.0 * protein)
    }

    var fatShare: Double {
        share(of: 9.0 * fat)
    }

    var carbsShare: Double {
        share(of: 4.0 * carbs)
    }

    var proteinPercent: Int {
        Int((proteinShare * 100).rounded())
    }

    var fatPercent: Int {
        Int((fatShare * 100).rounded())
    }

    var carbsPercent: Int {
        Int((carbsShare * 100).rounded())
    }

    func setTargetKcal(_ value: Int) {
        guard value != targetKcal else { return }
        targetKcal = max(value, 0)
        raisedToFloor = false
        if mode == .auto {
            rebalanceFromSplit()
        }
    }

    func commitFloor() {
        let floor = floorKcal
        guard targetKcal < floor, !isCalculated, !current.isSame(as: initial) else { return }
        targetKcal = floor
        floorClamped = true
        raisedToFloor = true
        if mode == .auto {
            rebalanceFromSplit()
        }
    }

    func useCalculated() {
        guard let calculated else { return }
        mode = .auto
        macroSplit = isManual ? .default : macroSplit
        targetKcal = calculated.kcal
        protein = calculated.protein
        fat = calculated.fat
        carbs = calculated.carbs
        raisedToFloor = false
        returnedToCalculated = true
    }

    func setProtein(_ value: Double) {
        protein = max(value, 0)
    }

    func setFat(_ value: Double) {
        fat = max(value, 0)
    }

    func setCarbs(_ value: Double) {
        carbs = max(value, 0)
    }

    func switchMode(to newMode: Mode) {
        guard newMode != mode else { return }
        switch newMode {
        case .auto:
            mode = .auto
            rebalanceFromSplit()
        case .custom:
            mode = .custom
        }
    }

    func applyFromMacros() {
        setTargetKcal(fromMacrosKcal)
        commitFloor()
    }

    var hasChanges: Bool {
        isCalculated ? isManual : !current.isSame(as: initial)
    }

    func save(uid: String) async -> Bool {
        guard !saving, !isTooLarge else { return false }
        if isCalculated {
            guard isManual else { return true }
            return await write { try await repository.resetDailyTarget(uid: uid) }
        }
        guard !current.isSame(as: initial) else { return true }
        commitFloor()
        let macrosG = MacroTargetsG(protein: protein, fat: fat, carbs: carbs)
        let split = MacroMath.split(fromGramsProtein: protein, fat: fat, carbs: carbs) ?? macroSplit
        return await write {
            try await repository.updateDailyTarget(
                uid: uid,
                dailyKcal: targetKcal,
                macrosG: macrosG,
                macroSplit: split
            )
        }
    }

    private func write(_ operation: () async throws -> Void) async -> Bool {
        saving = true
        saveFailed = false
        do {
            try await operation()
            saving = false
            return true
        } catch {
            Self.logger
                .error("[Profile] dailyTargetEditor.save failed: \(error.localizedDescription, privacy: .public)")
            saving = false
            saveFailed = true
            return false
        }
    }

    private func rebalanceFromSplit() {
        let grams = MacroGrams.from(dailyKcal: Double(targetKcal), split: macroSplit)
        protein = grams.protein
        fat = grams.fat
        carbs = grams.carbs
    }

    private func share(of macroKcal: Double) -> Double {
        let total = totalMacroKcal
        guard total > 0 else { return 0 }
        return macroKcal / total
    }
}
