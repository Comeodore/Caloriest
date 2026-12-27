import Foundation

nonisolated struct WeightJourney: Equatable {

    let startKg: Double
    let currentKg: Double
    let targetKg: Double

    init?(startKg: Double?, currentKg: Double?, goal: Goal?, targetKg: Double?) {
        guard let startKg, let currentKg, let targetKg, let goal else { return nil }
        switch goal {
        case .lose: guard targetKg < startKg else { return nil }
        case .gain: guard targetKg > startKg else { return nil }
        case .maintain: return nil
        }
        self.startKg = startKg
        self.currentKg = currentKg
        self.targetKg = targetKg
    }

    var changeKg: Double {
        currentKg - startKg
    }

    var fraction: Double {
        min(max(changeKg / (targetKg - startKg), 0), 1)
    }
}
