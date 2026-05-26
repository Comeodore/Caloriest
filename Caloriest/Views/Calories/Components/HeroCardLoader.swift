import FirebaseFirestore
import OSLog
import SwiftUI

struct HeroCardLoader: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary")

    static let fallbackDailyKcal: Int = 2000

    let day: CalendarDay

    @FirestoreQuery private var entries: [DiaryEntry]

    init(uid: String, day: CalendarDay) {
        self.day = day
        self._entries = FirestoreQuery(
            collectionPath: "users/\(uid)/diary",
            predicates: Self.predicates(for: day)
        )
    }

    private static func predicates(for day: CalendarDay) -> [QueryPredicate] {
        [
            .whereField("day", isEqualTo: day.iso),
            .order(by: "createdAt", descending: false)
        ]
    }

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

    private var goalKcal: Int {
        Self.fallbackDailyKcal
    }

    private var goalMacros: MacroGrams {
        MacroGrams.from(
            dailyKcal: Double(goalKcal),
            split: MacroSplit.default
        )
    }

    var body: some View {
        HeroCard(
            totals: totals,
            macroTotals: macroTotals,
            goalKcal: goalKcal,
            goalMacros: goalMacros
        )
        .onAppear {
            Self.logger
                .info(
                    "[Diary] HeroCardLoader.appear day=\(day.iso, privacy: .public) goalKcal=\(goalKcal, privacy: .public) fallbackGoal=true"
                )
        }
        .onChange(of: day) { _, newDay in
            Self.logger
                .info("[Diary] HeroCardLoader.day change → \(newDay.iso, privacy: .public)")
            $entries.predicates = Self.predicates(for: newDay)
        }
        .onChange(of: entries.count) { _, newCount in
            Self.logger
                .info(
                    "[Diary] HeroCardLoader.entries.count day=\(day.iso, privacy: .public) count=\(newCount, privacy: .public)"
                )
        }
    }
}
