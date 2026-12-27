import Foundation

@Observable
final nonisolated class OnboardingDraftViewModel {

    var sex: Sex?
    var dateOfBirth: Date?
    var heightCm: Double?
    var currentKg: Double?
    var activity: ActivityLevel?
    var goal: Goal?
    private var chosenTargetKg: Double?
    private var chosenPace: Double = 0.10

    var targetKg: Double? {
        get {
            guard let goal, goal != .maintain, let currentKg else { return chosenTargetKg }
            if let chosenTargetKg, let targetRange, targetRange.contains(chosenTargetKg) { return chosenTargetKg }
            return WheelStart.targetKg(goal: goal, currentKg: currentKg)
        }
        set {
            chosenTargetKg = newValue
        }
    }

    var paceFraction: Double {
        get {
            guard let goal, goal != .maintain, let sex, let tdee else { return chosenPace }
            return PaceOptions.clamp(chosenPace, to: goal, tdee: tdee, sex: sex)
        }
        set {
            chosenPace = newValue
        }
    }

    var paceStops: [PaceOption] {
        guard let goal, let tdee, let sex else { return [] }
        return PaceOptions.options(for: goal, tdee: tdee, sex: sex)
    }

    var activePace: PaceOption? {
        paceStops.first { abs($0.fraction - paceFraction) < 0.0001 } ?? paceStops.first
    }

    var targetDeltaKg: Double? {
        guard let currentKg, let targetKg else { return nil }
        return targetKg - currentKg
    }

    var targetRange: ClosedRange<Double>? {
        guard let goal, let currentKg else { return nil }
        return TargetWeight.range(goal: goal, currentKg: currentKg)
    }

    var noTargetText: String? {
        guard let goal, goal != .maintain, currentKg != nil, targetRange == nil else { return nil }
        return goal == .lose
            ? String(localized: "The lowest target is \(Quantity.kilograms(WeightLimits.minKg))")
            : String(localized: "The highest target is \(Quantity.kilograms(WeightLimits.maxKg))")
    }

    func startBodyIfMissing() {
        heightCm = heightCm ?? WheelStart.heightCm
        currentKg = currentKg ?? WheelStart.weightKg
    }

    var birthYear: Int? {
        get {
            dateOfBirth.map { AppCalendar.shared.component(.year, from: $0) }
        }
        set {
            dateOfBirth = newValue.flatMap { AppCalendar.shared.date(from: DateComponents(year: $0, month: 1, day: 1)) }
        }
    }

    var healthyRangeKg: ClosedRange<Double>? {
        heightCm.map(HealthyWeight.rangeKg)
    }

    var targetIsBelowHealthy: Bool {
        guard goal != .maintain, let targetKg, let heightCm else { return false }
        return HealthyWeight.isBelow(kg: targetKg, heightCm: heightCm)
    }

    var ageYears: Int? {
        guard let dob = dateOfBirth else { return nil }
        return Age.years(bornOn: dob, on: .today())
    }

    var bmr: Double? {
        guard let sex, let currentKg, let heightCm, let ageYears else { return nil }
        return BMR.mifflinStJeor(sex: sex, kg: currentKg, cm: heightCm, age: ageYears)
    }

    var tdee: Double? {
        guard let bmr, let activity else { return nil }
        return TDEE.tdee(bmr: bmr, activity: activity)
    }

    var dailyKcalRaw: Int? {
        guard let tdee, let goal else { return nil }
        return PaceKcal.dailyTargetRawKcal(
            tdee: tdee,
            goal: goal,
            paceFraction: paceFraction
        )
    }

    var dailyKcal: Int? {
        guard let tdee, let goal, let sex else { return nil }
        return PaceKcal.dailyTargetKcal(
            tdee: tdee,
            goal: goal,
            paceFraction: paceFraction,
            sex: sex
        )
    }

    var floorKcal: Int? {
        guard let sex, let tdee else { return nil }
        return KcalFloor.effective(for: sex, tdee: tdee)
    }

    var maintenanceKcal: Int? {
        tdee.map(DailyTarget.maintenanceKcal(tdee:))
    }

    var maintenanceDeltaKcal: Int? {
        guard let dailyKcal, let maintenanceKcal else { return nil }
        return dailyKcal - maintenanceKcal
    }

    var shareOverMaintenance: Double {
        guard floorEngaged, let maintenanceDeltaKcal, let maintenanceKcal, maintenanceKcal > 0 else { return deficitPct ?? 0 }
        return Double(maintenanceDeltaKcal) / Double(maintenanceKcal)
    }

    var forecast: PlanForecast? {
        PlanForecast(
            dailyKcal: dailyKcal,
            tdee: tdee,
            currentKg: currentKg,
            targetKg: goal == .maintain ? nil : targetKg
        )
    }

    var cannotLoseSafely: Bool {
        guard goal == .lose, let forecast else { return false }
        return !forecast.leads(towards: .lose)
    }

    var floorEngaged: Bool {
        guard let dailyKcalRaw, let dailyKcal else { return false }
        return dailyKcal != dailyKcalRaw
    }

    var deficitPct: Double? {
        guard let goal, goal != .maintain else { return nil }
        return goal == .lose ? -paceFraction : paceFraction
    }

    var macroSplit: MacroSplit {
        .default
    }
}

extension OnboardingDraftViewModel {

    struct Answers: Codable, Equatable {
        var sex: Sex?
        var dateOfBirth: Date?
        var heightCm: Double?
        var currentKg: Double?
        var activity: ActivityLevel?
        var goal: Goal?
        var targetKg: Double?
        var pace: Double?
    }

    var answers: Answers {
        get {
            Answers(
                sex: sex,
                dateOfBirth: dateOfBirth,
                heightCm: heightCm,
                currentKg: currentKg,
                activity: activity,
                goal: goal,
                targetKg: chosenTargetKg,
                pace: chosenPace
            )
        }
        set {
            sex = newValue.sex
            dateOfBirth = newValue.dateOfBirth
            heightCm = newValue.heightCm
            currentKg = newValue.currentKg
            activity = newValue.activity
            goal = newValue.goal
            chosenTargetKg = newValue.targetKg
            chosenPace = newValue.pace ?? chosenPace
        }
    }
}
