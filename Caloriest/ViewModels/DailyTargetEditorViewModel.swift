import Foundation
import OSLog

@Observable
final nonisolated class DailyTargetEditorViewModel {

    enum Mode: Equatable {
        case auto
        case custom
    }

    enum Field: Equatable {
        case calories
        case macro(Macro)
    }

    enum Problem: Equatable {
        case noCalories
        case noMacro
        case macrosOverCalories(Int)
        case macrosBelowMinimum(Int)

        var text: String {
            switch self {
            case .noCalories: String(localized: "Enter calories or all three macros")
            case .noMacro: String(localized: "Enter at least one macro")
            case let .macrosOverCalories(kcal): String(localized: "Macros are over \(Quantity.kcal(kcal))")
            case let .macrosBelowMinimum(kcal): String(localized: "Safe minimum is \(Quantity.kcal(kcal))")
            }
        }
    }

    private struct TypedMacro {
        let text: String
        let grams: Double?
    }

    private static let logger: Logger = .caloriest(.profile)
    static let maxKcal = NutritionLimits.dailyTargetKcal

    private let repository: ProfileRepositoryProtocol

    private(set) var mode: Mode
    private(set) var targetKcal: Int
    private var typed: [Macro: TypedMacro] = [:]
    private var typingOrder: [Macro] = Macro.allCases
    private var macroEdit: (macro: Macro, kcalBefore: Int)?
    private var gramsBeforeCalorieEdit: MacroGrams?

    let maintenanceKcal: Int?
    let sex: Sex
    private let isManual: Bool
    private let opensOnCustom: Bool
    private let initial: DayTarget
    private let calculatedForLatestWeight: CalculatedTarget?
    private var calculated: DayTarget?
    private(set) var calculatedForKg: Double?
    private var isCalculatedRaisedToFloor: Bool
    private(set) var isRecalculated: Bool = false
    private var returnedToCalculated: Bool = false
    var floorClamped: Bool = false
    var saving: Bool = false
    var saveFailed: Bool = false

    init(
        sex: Sex,
        initialKcal: Int,
        initialMacrosG: MacroTargetsG?,
        maintenanceKcal: Int?,
        calculated: CalculatedTarget? = nil,
        calculatedForLatestWeight: CalculatedTarget? = nil,
        isManual: Bool = false,
        repository: ProfileRepositoryProtocol = ProfileRepository()
    ) {
        let clampedKcal = min(max(initialKcal, 0), Self.maxKcal)
        self.repository = repository
        self.sex = sex
        self.maintenanceKcal = maintenanceKcal
        self.targetKcal = clampedKcal

        let auto = DayTarget.calculated(kcal: clampedKcal)
        let initial = initialMacrosG
            .map { DayTarget(kcal: clampedKcal, macros: MacroGrams(protein: $0.protein, fat: $0.fat, carbs: $0.carbs)) }
            ?? auto
        self.initial = initial
        self.isManual = isManual
        self.opensOnCustom = !initial.isSame(as: auto)
        self.calculated = isManual ? calculated?.target : initial
        self.calculatedForKg = calculated?.forKg
        self.isCalculatedRaisedToFloor = calculated?.isRaisedToFloor ?? false
        self.calculatedForLatestWeight = calculatedForLatestWeight

        self.mode = opensOnCustom ? .custom : .auto
        if opensOnCustom {
            setTyped(initial.macros)
        }
    }

    convenience init(
        profile: PrivateProfile,
        latestWeightKg: Double?,
        today: CalendarDay,
        repository: ProfileRepositoryProtocol = ProfileRepository()
    ) {
        let isManual = profile.manualDailyKcal != nil
        let stored = profile.currentTarget
        let forLatestWeight = latestWeightKg.flatMap { profile.calculatedTarget(forKg: $0, on: today) }
        let onOffer = profile.calculatedForKg.flatMap { profile.calculatedTarget(forKg: $0, on: today) } ?? forLatestWeight
        self.init(
            sex: profile.sex,
            initialKcal: stored?.kcal ?? CaloriesView.fallbackDailyKcal,
            initialMacrosG: profile.manualMacrosG,
            maintenanceKcal: latestWeightKg
                .flatMap { DailyTarget.Inputs(profile: profile, weightKg: $0, today: today) }
                .map(DailyTarget.maintenanceKcal),
            calculated: isManual ? onOffer : profile.calculatedTargetInForce(on: today),
            calculatedForLatestWeight: forLatestWeight,
            isManual: isManual,
            repository: repository
        )
    }

    var macros: MacroGrams? {
        guard let protein = grams(of: .protein), let fat = grams(of: .fat), let carbs = grams(of: .carbs) else { return nil }
        return MacroGrams(protein: protein, fat: fat, carbs: carbs)
    }

    func grams(of macro: Macro) -> Double? {
        switch mode {
        case .auto: targetKcal > 0 ? DayTarget.calculated(kcal: targetKcal).macros[macro] : nil
        case .custom: typed[macro]?.grams ?? gramsLeft(for: macro)
        }
    }

    func isTyped(_ macro: Macro) -> Bool {
        typed[macro]?.grams != nil
    }

    func text(of macro: Macro) -> String {
        typed[macro]?.text ?? ""
    }

    var isCalculated: Bool {
        guard !isManual || returnedToCalculated, let calculated else { return false }
        return isSame(as: calculated)
    }

    var calculatedKcalOnOffer: Int? {
        isCalculated ? nil : calculated?.kcal
    }

    var recalculationKg: Double? {
        guard isCalculated, let latestKg = calculatedForLatestWeight?.forKg, latestKg != calculatedForKg else { return nil }
        return latestKg
    }

    var kcalBefore: Int {
        initial.kcal
    }

    var isTooLarge: Bool {
        targetKcal > Self.maxKcal || macrosAreTooLarge
    }

    var macrosAreTooLarge: Bool {
        macroTooLarge != nil
    }

    var problem: Problem? {
        guard mode == .custom, !hasTypedMacro || !isUnchanged, !isToBeRaised else { return nil }
        if areAllTyped { return typedKcal < floorKcal ? .macrosBelowMinimum(floorKcal) : nil }
        guard targetKcal > 0 else { return .noCalories }
        guard hasTypedMacro else { return .noMacro }
        return typedKcal > targetKcal ? .macrosOverCalories(targetKcal) : nil
    }

    var fieldToFix: Field? {
        if targetKcal > Self.maxKcal { return lastTypedMacro ?? .calories }
        if let macroTooLarge { return .macro(macroTooLarge) }
        return switch problem {
        case .none: nil
        case .noCalories: .calories
        case .noMacro: .macro(.protein)
        case .macrosOverCalories, .macrosBelowMinimum: lastTypedMacro
        }
    }

    var floorKcal: Int {
        if let maintenanceKcal {
            return KcalFloor.effective(for: sex, tdee: Double(maintenanceKcal))
        }
        return KcalFloor.nhlbi(for: sex)
    }

    var maintenanceDelta: Int? {
        guard let maintenanceKcal, targetKcal > 0 else { return nil }
        return targetKcal - maintenanceKcal
    }

    func kcal(of macro: Macro) -> Double? {
        grams(of: macro).map { $0 * macro.kcalPerGram }
    }

    func share(of macro: Macro) -> Double? {
        macros.map { $0.split?[macro] ?? 0 }
    }

    func setTargetKcal(_ value: Int) {
        guard value != targetKcal else { return }
        targetKcal = max(value, 0)
        macroEdit = nil
        guard areAllTyped, let grams = gramsBeforeCalorieEdit ?? macros else { return }
        gramsBeforeCalorieEdit = grams
        setTyped(targetKcal > 0 ? scaled(grams) : grams)
    }

    func commitCalories() {
        let raises = isToBeRaised
        if areAllTyped, targetKcal == 0 {
            targetKcal = typedKcal
        }
        gramsBeforeCalorieEdit = nil
        guard raises else { return }
        targetKcal = floorKcal
        floorClamped = true
        if areAllTyped, let macros {
            setTyped(scaled(macros))
        }
    }

    func useCalculated() {
        guard let calculated else { return }
        mode = .auto
        clearMacros()
        targetKcal = calculated.kcal
        returnedToCalculated = true
        floorClamped = isCalculatedRaisedToFloor
    }

    func recalculate() {
        guard let calculatedForLatestWeight else { return }
        calculated = calculatedForLatestWeight.target
        calculatedForKg = calculatedForLatestWeight.forKg
        isCalculatedRaisedToFloor = calculatedForLatestWeight.isRaisedToFloor
        isRecalculated = true
        useCalculated()
    }

    func setText(_ text: String, of macro: Macro) {
        guard text != self.text(of: macro) else { return }
        let kcalBefore = macroEdit?.macro == macro ? macroEdit?.kcalBefore ?? targetKcal : targetKcal
        macroEdit = (macro, kcalBefore)
        gramsBeforeCalorieEdit = nil
        typed[macro] = TypedMacro(text: text, grams: Double(text))
        typingOrder.removeAll { $0 == macro }
        typingOrder.append(macro)
        targetKcal = areAllTyped ? typedKcal : kcalBefore
    }

    func leave(_ macro: Macro) {
        macroEdit = nil
        if !isTyped(macro) {
            typed[macro] = nil
        }
    }

    func switchMode(to newMode: Mode) {
        guard newMode != mode else { return }
        mode = newMode
        clearMacros()
        if targetKcal == 0 {
            commitCalories()
        }
    }

    var hasChanges: Bool {
        isRecalculated || (isCalculated ? isManual : !isUnchanged)
    }

    func save(uid: String) async -> Bool {
        guard !saving, !isTooLarge, problem == nil else { return false }
        guard hasChanges else { return true }
        if isCalculated, let calculatedForKg {
            return await write { try await repository.useCalculatedTarget(uid: uid, forKg: calculatedForKg) }
        }
        commitCalories()
        guard !floorClamped, let macros else { return false }
        let macrosG = MacroTargetsG(protein: macros.protein, fat: macros.fat, carbs: macros.carbs)
        let split = macros.split ?? .default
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

    private var isUnchanged: Bool {
        isSame(as: initial) && (macros != nil || !opensOnCustom)
    }

    private func isSame(as target: DayTarget) -> Bool {
        guard let macros else { return !hasTypedMacro && targetKcal == target.kcal }
        return DayTarget(kcal: targetKcal, macros: macros).isSame(as: target)
    }

    private var isToBeRaised: Bool {
        guard targetKcal < floorKcal, !isCalculated, !isUnchanged else { return false }
        return mode == .auto || targetKcal > 0 && (!areAllTyped || gramsBeforeCalorieEdit != nil)
    }

    private var macroTooLarge: Macro? {
        Macro.allCases.first { macro in
            grams(of: macro).map { ($0 * 10).rounded() / 10 > NutritionLimits.customMacroGrams } ?? false
        }
    }

    private var lastTypedMacro: Field? {
        typingOrder.last(where: isTyped).map(Field.macro)
    }

    private var hasTypedMacro: Bool {
        Macro.allCases.contains(where: isTyped)
    }

    private var areAllTyped: Bool {
        Macro.allCases.allSatisfy(isTyped)
    }

    private var typedKcalUnrounded: Double {
        Macro.allCases.reduce(0) { $0 + (typed[$1]?.grams ?? 0) * $1.kcalPerGram }
    }

    private var typedKcal: Int {
        Int(typedKcalUnrounded.rounded())
    }

    private func gramsLeft(for macro: Macro) -> Double? {
        guard hasTypedMacro, targetKcal > 0, typedKcal <= targetKcal else { return nil }
        let split = MacroSplit.default
        let shareLeft = Macro.allCases.filter { !isTyped($0) }.reduce(0) { $0 + split[$1] }
        let kcalLeft = max(Double(targetKcal) - typedKcalUnrounded, 0)
        return kcalLeft * split[macro] / shareLeft / macro.kcalPerGram
    }

    private func scaled(_ grams: MacroGrams) -> MacroGrams {
        .from(dailyKcal: Double(targetKcal), split: grams.split ?? .default)
    }

    private func setTyped(_ grams: MacroGrams) {
        for macro in Macro.allCases {
            typed[macro] = TypedMacro(text: MacroFormat.oneDecimal(grams[macro]), grams: grams[macro])
        }
    }

    private func clearMacros() {
        typed = [:]
        macroEdit = nil
        gramsBeforeCalorieEdit = nil
    }
}
