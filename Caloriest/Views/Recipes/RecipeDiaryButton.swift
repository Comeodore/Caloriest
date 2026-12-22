import FirebaseFirestore
import SwiftUI

struct RecipeDiaryButton: View {

    private struct AmountRequest: Identifiable {

        let meal: Meal
        let day: CalendarDay
        let lastUsedGrams: Double?

        var id: Meal {
            meal
        }
    }

    let dish: Dish
    let uid: String

    @FirestoreQuery private var recentDiary: [DiaryEntry]
    @State private var adder = RecipeDiaryAdder()
    @State private var amountRequest: AmountRequest?
    @Environment(DayClock.self) private var dayClock

    init(dish: Dish, uid: String) {
        self.dish = dish
        self.uid = uid
        self._recentDiary = FirestoreQuery(
            collectionPath: "users/\(uid)/diary",
            predicates: [
                .order(by: "updatedAt", descending: true),
                .limit(to: 200)
            ],
            decodingFailureStrategy: .ignore
        )
    }

    var body: some View {
        Menu {
            Section(menuTitle) {
                ForEach(Meal.allCases) { meal in
                    Button(meal.displayName) {
                        choose(meal)
                    }
                }
            }
        } label: {
            RecipeMainButtonLabel(title: title, systemImage: symbol, isBusy: adder.isAdding)
        }
        .menuOrder(.fixed)
        .buttonStyle(.plain)
        .allowsHitTesting(adder.isIdle)
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: adder.addedMeal)
        .sheet(item: $amountRequest) { request in
            AmountOneView(
                item: .recipe(dish, lastUsedGrams: request.lastUsedGrams),
                meal: request.meal,
                uid: uid,
                day: request.day,
                opensTheSheet: true,
                route: .constant([])
            ) {
                amountRequest = nil
                adder.confirm(request.meal)
            }
        }
        .alert("Couldn't add to the diary", isPresented: failureBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(adder.failure ?? "")
        }
    }

    private var isWholeOnly: Bool {
        RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG)
    }

    private var menuTitle: String {
        isWholeOnly ? dish.summaryLine : String(localized: "Choose a meal")
    }

    private var title: String {
        guard let meal = adder.addedMeal else { return String(localized: "Add to diary") }
        return meal.addedMessage
    }

    private var symbol: String {
        adder.addedMeal == nil ? "plus" : "checkmark"
    }

    private var failureBinding: Binding<Bool> {
        Binding(
            get: { adder.failure != nil },
            set: { shown in
                if !shown {
                    adder.failure = nil
                }
            }
        )
    }

    private func choose(_ meal: Meal) {
        dayClock.refresh()
        let day = dayClock.today
        guard isWholeOnly else {
            amountRequest = AmountRequest(meal: meal, day: day, lastUsedGrams: lastUsedGrams)
            return
        }
        Task {
            await adder.addWholeRecipe(dish, to: meal, on: day, uid: uid)
        }
    }

    private var lastUsedGrams: Double? {
        guard let dishId = dish.id else { return nil }
        return recentDiary.first { $0.dishId?.split(separator: "/").last.map(String.init) == dishId }?.grams
    }
}
