import CaloriestShared
import Foundation
import OSLog

@Observable
final nonisolated class DailyTargetEditorViewModel {

    enum Mode: Equatable {
        case auto
        case custom
    }

    private static let logger: Logger = .caloriest(.profile)
    static let maxKcal: Int = 9999

    private let repository: ProfileRepositoryProtocol

    var mode: Mode
    var targetKcal: Int
    var protein: Double
    var fat: Double
    var carbs: Double
    var macroSplit: MacroSplit

    let maintenanceKcal: Int?
    let sex: Sex
    var floorClamped: Bool = false
    var saving: Bool = false
    var saveFailed: Bool = false

    init(
        sex: Sex,
        macroSplit: MacroSplit,
        initialKcal: Int,
        initialMacrosG: MacroTargetsG?,
        maintenanceKcal: Int?,
        repository: ProfileRepositoryProtocol = ProfileRepository()
    ) {
        let clampedKcal = min(max(initialKcal, 0), Self.maxKcal)
        self.repository = repository
        self.sex = sex
        self.maintenanceKcal = maintenanceKcal
        self.targetKcal = clampedKcal

        if let initialMacrosG {
            self.mode = .custom
            self.protein = initialMacrosG.protein
            self.fat = initialMacrosG.fat
            self.carbs = initialMacrosG.carbs
            self.macroSplit = MacroMath.split(
                fromGramsProtein: initialMacrosG.protein,
                fat: initialMacrosG.fat,
                carbs: initialMacrosG.carbs
            ) ?? macroSplit
        } else {
            self.mode = .auto
            self.macroSplit = macroSplit
            let grams = MacroGrams.from(dailyKcal: Double(clampedKcal), split: macroSplit)
            self.protein = grams.protein
            self.fat = grams.fat
            self.carbs = grams.carbs
        }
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
        targetKcal = min(max(value, 0), Self.maxKcal)
        if mode == .auto {
            rebalanceFromSplit()
        }
    }

    func commitFloor() {
        let floor = floorKcal
        guard targetKcal > 0, targetKcal < floor else { return }
        Self.logger
            .info("[Profile] dailyTargetEditor.floorClamp from=\(self.targetKcal, privacy: .public) to=\(floor, privacy: .public)")
        targetKcal = floor
        floorClamped = true
        if mode == .auto {
            rebalanceFromSplit()
        }
    }

    func setProtein(_ value: Double) {
        protein = clampGrams(value)
    }

    func setFat(_ value: Double) {
        fat = clampGrams(value)
    }

    func setCarbs(_ value: Double) {
        carbs = clampGrams(value)
    }

    func switchMode(to newMode: Mode) {
        guard newMode != mode else { return }
        Self.logger.info("[Profile] dailyTargetEditor.modeSwitch to=\(String(describing: newMode), privacy: .public)")
        switch newMode {
        case .auto:
            mode = .auto
            rebalanceFromSplit()
        case .custom:
            mode = .custom
        }
    }

    func applyFromMacros() {
        let kcal = fromMacrosKcal
        Self.logger.info("[Profile] dailyTargetEditor.fromMacros applied kcal=\(kcal, privacy: .public)")
        setTargetKcal(kcal)
        commitFloor()
    }

    func save(uid: String) async -> Bool {
        guard !saving else { return false }
        let floor = floorKcal
        if targetKcal <= 0 || targetKcal < floor {
            targetKcal = floor
            floorClamped = true
            if mode == .auto {
                rebalanceFromSplit()
            }
        }
        saving = true
        saveFailed = false
        Self.logger
            .info(
                "[Profile] dailyTargetEditor.save start uid=\(uid, privacy: .private) mode=\(String(describing: self.mode), privacy: .public)"
            )
        let macrosG = MacroTargetsG(protein: protein, fat: fat, carbs: carbs)
        let split = MacroMath.split(fromGramsProtein: protein, fat: fat, carbs: carbs) ?? macroSplit
        do {
            try await repository.updateDailyTarget(
                uid: uid,
                dailyKcal: targetKcal,
                macrosG: macrosG,
                macroSplit: split
            )
            Self.logger.notice("[Profile] dailyTargetEditor.save success uid=\(uid, privacy: .private)")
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

    private func clampGrams(_ value: Double) -> Double {
        min(max(value, 0), 999.9)
    }
}
