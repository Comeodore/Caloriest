import CaloriestShared
import Foundation

nonisolated struct RevealMetrics {

    let goal: Goal?
    let tdee: Double?
    let sex: Sex?
    let activity: ActivityLevel?
    let paceFraction: Double
    let dailyKcal: Int?
    let pacePerWeekKgDerived: Double?
    let currentKg: Double?
    let targetKg: Double?
    let macroSplit: MacroSplit

    var showsPaceCard: Bool {
        switch goal {
        case .lose, .gain: true
        case .maintain, .none: false
        }
    }

    var stops: [PaceOption] {
        guard let goal, let tdee, let sex else { return [] }
        return PaceOptions.options(for: goal, tdee: tdee, sex: sex)
    }

    var safeIndex: Int {
        guard !stops.isEmpty else { return 0 }
        if let idx = stops.firstIndex(where: { abs($0.fraction - paceFraction) < 0.0001 }) {
            return idx
        }
        return 0
    }

    var activeStop: PaceOption? {
        guard !stops.isEmpty else { return nil }
        return stops[safeIndex]
    }

    var displayedKcal: Int {
        dailyKcal ?? 0
    }

    var directionSign: String {
        switch goal {
        case .gain: "+"
        case .lose: "−"
        default: ""
        }
    }

    var paceString: String {
        let kgPerWeek = pacePerWeekKgDerived ?? 0
        let formatted = String(format: "%.2f", kgPerWeek)
        return formatted.hasPrefix("0.") ? String(formatted.dropFirst()) : formatted
    }

    var paceFractionPercentString: String {
        let percent = Int((paceFraction * 100.0).rounded())
        return "\(percent)%"
    }

    var paceCardHeader: String {
        switch goal {
        case .gain: "CALORIE SURPLUS"
        case .lose: "CALORIE DEFICIT"
        case .maintain, .none: ""
        }
    }

    var activityLabel: String {
        guard let activity else { return "" }
        switch activity {
        case .sedentary: return "sedentary"
        case .light: return "light"
        case .moderate: return "moderate"
        case .active: return "active"
        case .veryActive: return "very active"
        }
    }

    var formulaCopy: String {
        showsPaceCard
            ? "Mifflin–St Jeor × your activity × your pace"
            : "Mifflin–St Jeor × your activity"
    }

    var macros: MacroGrams {
        MacroGrams.from(dailyKcal: Double(displayedKcal), split: macroSplit)
    }

    var weeks: Int {
        guard let currentKg, let targetKg else { return 1 }
        let delta = abs(currentKg - targetKg)
        guard let pace = pacePerWeekKgDerived, pace > 0 else { return 1 }
        return max(1, Int((delta / pace).rounded()))
    }

    var summaryDailyKcal: Int {
        guard let tdee else { return 0 }
        return abs(displayedKcal - Int(tdee.rounded()))
    }

    var floorKcal: Int {
        guard let sex, let tdee else { return 0 }
        return KcalFloor.effective(for: sex, tdee: tdee)
    }
}
