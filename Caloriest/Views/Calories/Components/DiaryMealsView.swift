import SwiftUI

struct DiaryMealsView: View {

    let uid: String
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
    }

    private var orderedMeals: [Meal] {
        Meal.allCases.sorted { $0.sortOrder < $1.sortOrder }
    }

    private func displayedEntries(for meal: Meal) -> [DiaryEntry] {
        entries.filter { $0.meal == meal }
    }
}
