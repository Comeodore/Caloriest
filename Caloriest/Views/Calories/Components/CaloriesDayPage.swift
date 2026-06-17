import CaloriestShared
import OSLog
import SwiftUI

struct CaloriesDayPage: View {

    private static let logger: Logger = .caloriest(.diary)

    let uid: String
    let day: CalendarDay
    let entries: [DiaryEntry]
    let dishes: [Dish]
    let goalKcal: Int
    let goalMacros: MacroGrams
    let goalPending: Bool
    let onAddToMeal: (Meal) -> Void
    let onEditEntry: (DiaryEntry) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HeroCardLoader(
                day: day,
                entries: entries,
                goalKcal: goalKcal,
                goalMacros: goalMacros,
                goalPending: goalPending
            )
            .padding(.top, 4)
            .accessibilityIdentifier(AccessibilityID.Calories.heroCard)
            DiaryMealsView(
                uid: uid,
                day: day,
                entries: entries,
                dishes: dishes,
                onAddToMeal: onAddToMeal,
                onEditEntry: onEditEntry
            )
        }
        .onAppear {
            Self.logger
                .info("[Diary] CaloriesDayPage.appear day=\(day.iso, privacy: .public) entries=\(entries.count, privacy: .public)")
        }
    }
}
