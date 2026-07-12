import SwiftUI

struct CaloriesDayPage: View {

    let uid: String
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
                entries: entries,
                goalKcal: goalKcal,
                goalMacros: goalMacros,
                goalPending: goalPending
            )
            .padding(.top, 4)
            DiaryMealsView(
                uid: uid,
                entries: entries,
                dishes: dishes,
                onAddToMeal: onAddToMeal,
                onEditEntry: onEditEntry
            )
        }
    }
}
