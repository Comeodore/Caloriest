import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct DiaryMealsView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary")

    let uid: String
    let day: CalendarDay
    let onAddToMeal: (Meal) -> Void

    @FirestoreQuery private var entries: [DiaryEntry]

    init(uid: String, day: CalendarDay, onAddToMeal: @escaping (Meal) -> Void) {
        self.uid = uid
        self.day = day
        self.onAddToMeal = onAddToMeal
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
        .onChange(of: day) { _, newDay in
            Self.logger
                .info("[Diary] DiaryMealsView.day change → \(newDay.iso, privacy: .public)")
            $entries.predicates = Self.predicates(for: newDay)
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
        if UITestEnvironment.isRunningUITests, UITestEnvironment.shouldSeedDiaryFixture {
            return UITestEnvironment.diaryFixture(day: day.iso).filter { $0.meal == meal }
        }
        return entries.filter { $0.meal == meal }
    }
}
