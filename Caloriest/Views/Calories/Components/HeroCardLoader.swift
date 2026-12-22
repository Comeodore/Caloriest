import SwiftUI

struct HeroCardLoader: View {

    let entries: [DiaryEntry]
    let goalKcal: Int
    let goalMacros: MacroGrams
    let goalPending: Bool

    @Environment(DiaryDeletionCoordinator.self) private var deletions

    private var keptEntries: [DiaryEntry] {
        entries.filter { entry in
            guard let id = entry.id else { return true }
            return deletions.pending[id] == nil
        }
    }

    private var totals: CachedMacros {
        let summary = DailyTotals.from(entries: keptEntries)
        return CachedMacros(
            kcal: summary.consumedKcal,
            p: summary.consumedProtein,
            f: summary.consumedFat,
            c: summary.consumedCarbs
        )
    }

    private var macroTotals: DailyMacroTotals {
        DailyMacroTotals.from(entries: keptEntries)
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
