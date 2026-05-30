import CaloriestShared
import OSLog
import SwiftUI

struct DiaryMealsView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary")

    let uid: String
    let day: CalendarDay
    let entries: [DiaryEntry]
    let onAddToMeal: (Meal) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(orderedMeals) { meal in
                MealSection(
                    meal: meal,
                    entries: displayedEntries(for: meal),
                    uid: uid,
                    day: day
                ) {
                    onAddToMeal(meal)
                }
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
