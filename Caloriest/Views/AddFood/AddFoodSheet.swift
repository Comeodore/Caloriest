import CaloriestShared
import OSLog
import SwiftUI

enum AddSheetRoute: Hashable {
    case scan
    case searchDB(seed: String)
    case custom(prefillName: String?)
    case amountOne(CartItem)
    case amounts([CartItem])
}

struct AddFoodSheet: View {

    private static let logger: Logger = .caloriest(.addFood)

    let meal: Meal
    let uid: String
    let day: CalendarDay
    let libraryFoods: [Food]
    let dishes: [Dish]
    let recentDiary: [DiaryEntry]

    @Environment(\.dismiss) private var dismiss
    @State private var route: [AddSheetRoute] = []
    @State private var cart: [CartItem] = []
    @State private var extraRecents: [CartItem] = []
    @State private var query: String = ""
    @State private var fixedRecipeCommitVM: CartCommitViewModel?

    var body: some View {
        NavigationStack(path: $route) {
            AddFoodLandingView(
                meal: meal,
                uid: uid,
                day: day,
                libraryFoods: libraryFoods,
                dishes: dishes,
                recentDiary: recentDiary,
                route: $route,
                cart: $cart,
                extraRecents: $extraRecents,
                query: $query,
                onCancel: handleCancel,
                onCommitFixedRecipe: handleCommitFixedRecipe
            )
            .navigationDestination(for: AddSheetRoute.self) { destination in
                view(for: destination)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.sheet)
        .alert("Couldn't add to the diary", isPresented: fixedRecipeErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            if let message = fixedRecipeCommitVM?.commitError?.errorDescription {
                Text(message)
            }
        }
        .onAppear {
            Self.logger.info("[AddFood] AddFoodSheet.appear meal=\(meal.rawValue, privacy: .public) uid=\(uid, privacy: .private)")
        }
        .onDisappear {
            Self.logger.info("[AddFood] AddFoodSheet.disappear meal=\(meal.rawValue, privacy: .public)")
        }
    }

    @ViewBuilder
    private func view(for destination: AddSheetRoute) -> some View {
        switch destination {
        case .scan:
            ScanView(meal: meal, uid: uid, route: $route, onAdd: handleSubScreenAdd)
        case let .searchDB(seed):
            SearchDBView(seed: seed, route: $route, onAdd: handleSubScreenAdd)
        case let .custom(prefillName):
            CustomProductView(prefillName: prefillName, route: $route, onAdd: handleSubScreenAdd)
        case let .amountOne(item):
            AmountOneView(item: item, meal: meal, uid: uid, day: day, route: $route, onCommitted: handleCancel)
        case let .amounts(items):
            AmountsView(items: items, meal: meal, uid: uid, day: day, route: $route, onCommitted: handleCancel)
        }
    }

    private func handleSubScreenAdd(_ item: CartItem) {
        query = ""
        if !extraRecents.contains(where: { $0.id == item.id }) {
            extraRecents.insert(item, at: 0)
        }
        guard !cart.contains(where: { $0.id == item.id }) else {
            Self.logger.info("[AddFood] AddFoodSheet.subScreenAdd duplicate id=\(item.id, privacy: .public)")
            return
        }
        cart.append(item)
        Self.logger.info("[AddFood] AddFoodSheet.subScreenAdd id=\(item.id, privacy: .public) count=\(cart.count, privacy: .public)")
    }

    private var fixedRecipeErrorBinding: Binding<Bool> {
        Binding(
            get: { fixedRecipeCommitVM?.commitError != nil },
            set: { if !$0 { fixedRecipeCommitVM?.commitError = nil } }
        )
    }

    private func handleCommitFixedRecipe(_ item: CartItem) {
        Self.logger.info("[AddFood] AddFoodSheet.commitFixedRecipe id=\(item.id, privacy: .public)")
        let vm = CartCommitViewModel(items: [item], meal: meal, day: day)
        fixedRecipeCommitVM = vm
        Task {
            let committed = await vm.commit(uid: uid)
            if committed {
                handleCancel()
            }
        }
    }

    private func handleCancel() {
        Self.logger.info("[AddFood] AddFoodSheet.cancel meal=\(meal.rawValue, privacy: .public)")
        dismiss()
    }
}
