import SwiftUI

enum AddSheetRoute: Hashable {
    case scan
    case searchDB(seed: String)
    case custom(ProductPrefill)
    case amountOne(CartItem)
    case amounts([CartItem])
}

struct AddFoodSheet: View {

    let uid: String
    let day: CalendarDay
    let libraryFoods: [Food]
    let dishes: [Dish]
    let recentDiary: [DiaryEntry]

    @Environment(\.dismiss) private var dismiss
    @State private var diaryAtOpen: [DiaryEntry]
    @State private var meal: Meal
    @State private var route: [AddSheetRoute] = []
    @State private var cart: [CartItem] = []
    @State private var extraRecents: [CartItem] = []
    @State private var query: String = ""
    @State private var asksBeforeDiscard = false
    @State private var recipeBuilder: Presented<String>?
    @State private var hint: FormHint?

    init(
        meal: Meal,
        uid: String,
        day: CalendarDay,
        libraryFoods: [Food],
        dishes: [Dish],
        recentDiary: [DiaryEntry]
    ) {
        self.uid = uid
        self.day = day
        self.libraryFoods = libraryFoods
        self.dishes = dishes
        self.recentDiary = recentDiary
        self._diaryAtOpen = State(initialValue: recentDiary)
        self._meal = State(initialValue: meal)
    }

    var body: some View {
        NavigationStack(path: $route) {
            AddFoodLandingView(
                meal: $meal,
                uid: uid,
                day: day,
                libraryFoods: libraryFoods,
                dishes: dishes,
                recentDiary: diaryAtOpen,
                route: $route,
                cart: $cart,
                extraRecents: $extraRecents,
                query: $query,
                onCreateRecipe: { recipeBuilder = Presented($0) },
                onCancel: handleCancelTap
            )
            .hintToast($hint)
            .navigationDestination(for: AddSheetRoute.self) { destination in
                view(for: destination)
            }
        }
        .fullScreenCover(item: $recipeBuilder) { seed in
            RecipeBuilderCover(uid: uid, seedName: seed.value) { hint = $0.map { .note($0.message) } }
                .id(seed.id)
        }
        .onChange(of: recentDiary) { _, entries in
            if diaryAtOpen.isEmpty { diaryAtOpen = entries }
        }
        .asksBeforeClosing(!cart.isEmpty) { asksBeforeDiscard = true }
        .discardAlert(
            "Discard your selection?",
            message: "The selected items are not in your diary yet.",
            keepTitle: "Keep choosing",
            discardTitle: "Discard selection",
            isPresented: $asksBeforeDiscard,
            onDiscard: close
        )
    }

    @ViewBuilder
    private func view(for destination: AddSheetRoute) -> some View {
        switch destination {
        case .scan:
            ScanView(uid: uid, route: $route, onAdd: handleSubScreenAdd)
        case let .searchDB(seed):
            SearchDBView(
                seed: seed,
                ownProducts: OwnProducts(foods: libraryFoods),
                route: $route,
                onAdd: handleSubScreenAdd,
                onEnrich: handleEnrich
            )
        case let .custom(prefill):
            ProductFormView(
                prefill: prefill,
                uid: uid,
                onSaved: { handleCreated($0.cartItem) },
                onLeave: leaveProductForm,
                onClose: handleProductDiscardedOnClose
            )
        case let .amountOne(item):
            AmountOneView(item: item, meal: meal, uid: uid, day: day, route: $route, onCommitted: close)
        case let .amounts(items):
            AmountsView(items: items, meal: meal, uid: uid, day: day, route: $route, onCommitted: close)
        }
    }

    private var history: ProductHistory {
        ProductHistory(foods: libraryFoods, entries: diaryAtOpen)
    }

    private func handleSubScreenAdd(_ picked: CartItem) {
        let item = history.remembering(picked)
        query = ""
        if !extraRecents.contains(where: { $0.id == item.id }) {
            extraRecents.insert(item, at: 0)
        }
        guard !cart.contains(where: { $0.id == item.id }) else {
            return
        }
        cart.append(item)
    }

    private func handleCreated(_ item: CartItem) {
        handleSubScreenAdd(item)
        route.removeAll()
    }

    private func handleEnrich(originalId: String, enriched picked: CartItem) {
        let enriched = history.remembering(picked)
        cart = CartItem.replacing(cart, id: originalId, with: enriched)
        extraRecents = CartItem.replacing(extraRecents, id: originalId, with: enriched)
    }

    private func leaveProductForm() {
        guard case .custom = route.last else { return }
        route.removeLast()
    }

    private func handleProductDiscardedOnClose() {
        guard cart.isEmpty else {
            leaveProductForm()
            return
        }
        close()
    }

    private func handleCancelTap() {
        guard cart.isEmpty else {
            asksBeforeDiscard = true
            return
        }
        close()
    }

    private func close() {
        dismiss()
    }
}
