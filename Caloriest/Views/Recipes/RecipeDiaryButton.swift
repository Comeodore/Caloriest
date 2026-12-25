import SwiftUI

struct RecipeDiaryButton: View {

    private struct AmountRequest {
        let meal: Meal
        let day: CalendarDay
        let lastUsedGrams: Double?
    }

    let dish: Dish
    let uid: String

    @Stored(.recentDiary) private var recentDiary: [DiaryEntry]
    @State private var adder = RecipeDiaryAdder()
    @State private var amountRequest: Presented<AmountRequest>?
    @Environment(DayClock.self) private var dayClock

    init(dish: Dish, uid: String) {
        self.dish = dish
        self.uid = uid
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
            MainButtonLabel(title: title, systemImage: symbol, isBusy: adder.isAdding)
        }
        .menuOrder(.fixed)
        .menuStyle(.button)
        .buttonStyle(.main)
        .allowsHitTesting(adder.isIdle)
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: adder.addedMeal)
        .sheet(item: $amountRequest) { request in
            AmountOneView(
                item: .recipe(dish, lastUsedGrams: request.value.lastUsedGrams),
                meal: request.value.meal,
                uid: uid,
                day: request.value.day,
                opensTheSheet: true,
                route: .constant([])
            ) {
                amountRequest = nil
                adder.confirm(request.value.meal)
            }
            .id(request.id)
        }
        .failureAlert("Couldn't add to the diary", message: adder.failure ?? "", isPresented: $adder.failure.isPresent())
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

    private func choose(_ meal: Meal) {
        dayClock.refresh()
        let day = dayClock.today
        guard isWholeOnly else {
            amountRequest = Presented(AmountRequest(meal: meal, day: day, lastUsedGrams: lastUsedGrams))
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
