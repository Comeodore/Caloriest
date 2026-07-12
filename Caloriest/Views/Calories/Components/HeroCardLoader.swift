import SwiftUI

struct HeroCardLoader: View {

    let entries: [DiaryEntry]
    let goalKcal: Int
    let goalMacros: MacroGrams
    let goalPending: Bool

    private var totals: CachedMacros {
        let summary = DailyTotals.from(entries: entries)
        return CachedMacros(
            kcal: summary.consumedKcal,
            p: summary.consumedProtein,
            f: summary.consumedFat,
            c: summary.consumedCarbs
        )
    }

    private var macroTotals: DailyMacroTotals {
        DailyMacroTotals.from(entries: entries)
    }

    var body: some View {
        HeroCard(
            totals: totals,
            macroTotals: macroTotals,
            goalKcal: goalKcal,
            goalMacros: goalMacros,
            goalPending: goalPending
        )
    }
}
