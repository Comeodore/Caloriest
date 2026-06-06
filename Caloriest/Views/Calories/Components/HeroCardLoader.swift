import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct HeroCardLoader: View {

    let uid: String
    let day: CalendarDay
    let entries: [DiaryEntry]

    var body: some View {
        HeroCardLoaderBody(uid: uid, day: day, entries: entries)
    }
}

private struct HeroCardLoaderBody: View {

    private static let logger: Logger = .caloriest(.diary)

    static let fallbackDailyKcal: Int = 2000

    let day: CalendarDay
    let entries: [DiaryEntry]

    @FirestoreQuery private var profiles: [PrivateProfile]
    @FirestoreQuery private var latestWeights: [WeightEntry]

    init(uid: String, day: CalendarDay, entries: [DiaryEntry]) {
        self.day = day
        self.entries = entries
        self._profiles = FirestoreQuery(collectionPath: "users/\(uid)/private")
        self._latestWeights = FirestoreQuery(
            collectionPath: "users/\(uid)/weights",
            predicates: [
                .order(by: "updatedAt", descending: true),
                .limit(to: 1)
            ]
        )
    }

    private var profile: PrivateProfile? {
        profiles.first
    }

    private var latestWeightKg: Double? {
        latestWeights.first?.kg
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

    private var computedGoalKcal: Int? {
        guard let profile, let latestWeightKg else { return nil }
        let dob = profile.dateOfBirth.dateValue()
        guard let age = AppCalendar.shared.dateComponents([.year], from: dob, to: Date()).year else {
            return nil
        }
        return DailyTarget.kcal(
            DailyTarget.Inputs(
                sex: profile.sex,
                weightKg: latestWeightKg,
                heightCm: profile.heightCm,
                age: age,
                activity: profile.activity,
                goal: profile.goal,
                deficitPct: profile.deficitPct
            )
        )
    }

    private var goalKcal: Int {
        computedGoalKcal ?? Self.fallbackDailyKcal
    }

    private var goalSplit: MacroSplit {
        profile?.macroSplit ?? MacroSplit.default
    }

    private var goalMacros: MacroGrams {
        MacroGrams.from(dailyKcal: Double(goalKcal), split: goalSplit)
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
                    "[Diary] HeroCardLoader.appear day=\(day.iso, privacy: .public) goalKcal=\(goalKcal, privacy: .public) computed=\(computedGoalKcal != nil, privacy: .public)"
                )
        }
        .onChange(of: computedGoalKcal) { _, newValue in
            Self.logger
                .info(
                    "[Diary] HeroCardLoader.target day=\(day.iso, privacy: .public) goalKcal=\(goalKcal, privacy: .public) computed=\(newValue != nil, privacy: .public)"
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
