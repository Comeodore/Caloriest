import CaloriestShared
import OSLog
import SwiftUI

struct HeroCardLoader: View {

    private static let logger: Logger = .caloriest(.diary)

    let day: CalendarDay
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
        .onAppear {
            Self.logger
                .info(
                    "[Diary] HeroCardLoader.appear day=\(day.iso, privacy: .public) goalKcal=\(goalKcal, privacy: .public) goalPending=\(goalPending, privacy: .public) entries=\(entries.count, privacy: .public)"
                )
        }
        .onChange(of: entries.count) { _, newCount in
            Self.logger
                .info(
                    "[Diary] HeroCardLoader.entries.count day=\(day.iso, privacy: .public) count=\(newCount, privacy: .public)"
                )
        }
    }
}
