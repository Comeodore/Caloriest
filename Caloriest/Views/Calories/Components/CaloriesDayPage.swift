import SwiftUI

struct CaloriesDayPage: View {

    let uid: String
    let entries: [DiaryEntry]
    let dishes: [Dish]
    let goalKcal: Int
    let goalMacros: MacroGrams
    let goalPending: Bool
    let isFirstMeal: Bool
    let onAddFirstMeal: () -> Void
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
            ZStack(alignment: .top) {
                if isFirstMeal {
                    FirstMealCard(onAdd: onAddFirstMeal)
                        .padding(.top, 20)
                        .padding(.horizontal, 16)
                        .transition(.opacity)
                } else {
                    DiaryMealsView(
                        uid: uid,
                        entries: entries,
                        dishes: dishes,
                        onAddToMeal: onAddToMeal,
                        onEditEntry: onEditEntry
                    )
                    .transition(.opacity)
                }
            }
            .animation(AppMotion.ease(duration: AppMotion.Duration.coldDayReveal), value: isFirstMeal)
        }
    }
}
