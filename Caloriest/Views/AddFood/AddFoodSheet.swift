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
    @State private var meal: Meal
    @State private var route: [AddSheetRoute] = []
    @State private var cart: [CartItem] = []
    @State private var extraRecents: [CartItem] = []
    @State private var query: String = ""
    @State private var asksBeforeDiscard = false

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
                recentDiary: recentDiary,
                route: $route,
                cart: $cart,
                extraRecents: $extraRecents,
                query: $query,
                onCancel: handleCancelTap
            )
            .navigationDestination(for: AddSheetRoute.self) { destination in
                view(for: destination)
            }
        }
        .asksBeforeClosing(!cart.isEmpty) { asksBeforeDiscard = true }
        .alert("Discard your selection?", isPresented: $asksBeforeDiscard) {
            Button("Keep choosing", role: .cancel) {}
            Button("Discard selection", role: .destructive, action: close)
        } message: {
            Text("The selected items are not in your diary yet.")
        }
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
        ProductHistory(foods: libraryFoods, entries: recentDiary)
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
