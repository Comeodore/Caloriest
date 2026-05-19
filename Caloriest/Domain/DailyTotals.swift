import Foundation

nonisolated struct DailyTotals: Equatable, Sendable {
    var consumedKcal: Double
    var consumedProtein: Double
    var consumedFat: Double
    var consumedCarbs: Double

    static let zero = DailyTotals(
        consumedKcal: 0,
        consumedProtein: 0,
        consumedFat: 0,
        consumedCarbs: 0
    )

    static func from(entries: [DiaryEntry]) -> DailyTotals {
        let sum = entries.reduce(CachedMacros.zero) { $0 + $1.cachedMacros }
        return DailyTotals(
            consumedKcal: sum.kcal,
            consumedProtein: sum.p,
            consumedFat: sum.f,
            consumedCarbs: sum.c
        )
    }

    static func from(entries: [DiaryEntry], meal: Meal) -> DailyTotals {
        from(entries: entries.filter { $0.meal == meal })
    }
}

nonisolated struct DailyMacroTotals: Equatable, Sendable {

    let consumedProtein: Double?
    let consumedFat: Double?
    let consumedCarbs: Double?

    static let allNil = DailyMacroTotals(
        consumedProtein: nil,
        consumedFat: nil,
        consumedCarbs: nil
    )

    static func from(entries: [DiaryEntry]) -> DailyMacroTotals {

        let macrosKnown = entries.filter { entry in
            let m = entry.cachedMacros

            return m.p != 0 || m.f != 0 || m.c != 0
        }
        guard !macrosKnown.isEmpty else { return .allNil }
        let sum = macrosKnown.reduce(CachedMacros.zero) { $0 + $1.cachedMacros }
        return DailyMacroTotals(
            consumedProtein: sum.p,
            consumedFat: sum.f,
            consumedCarbs: sum.c
        )
    }
}
