import CaloriestShared
import OSLog
import SwiftUI

struct DiaryMealsView: View {

    private static let logger: Logger = .caloriest(.diary)

    let uid: String
    let day: CalendarDay
    let entries: [DiaryEntry]
    let dishes: [Dish]
    let onAddToMeal: (Meal) -> Void
    let onEditEntry: (DiaryEntry) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(orderedMeals) { meal in
                MealSection(
                    meal: meal,
                    entries: displayedEntries(for: meal),
                    uid: uid,
                    dishes: dishes,
                    onAdd: { onAddToMeal(meal) },
                    onEdit: onEditEntry
                )
            }
        }
        .onAppear {
            Self.logger.info("[Diary] DiaryMealsView.appear day=\(day.iso, privacy: .public)")
        }
        .onChange(of: entries.count) { _, newCount in
            Self.logger
                .info("[Diary] DiaryMealsView.entries.count day=\(day.iso, privacy: .public) count=\(newCount, privacy: .public)")
        }
    }

    private var orderedMeals: [Meal] {
        Meal.allCases.sorted { $0.sortOrder < $1.sortOrder }
    }

    private func displayedEntries(for meal: Meal) -> [DiaryEntry] {
        entries.filter { $0.meal == meal }
    }
}
