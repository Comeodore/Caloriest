import Foundation

nonisolated struct SavedProduct {

    let foodId: String
    let food: Food
    var updatedPastEntries = false

    var cartItem: CartItem {
        cartItem(lastLoggedGrams: nil)
    }

    func refreshing(_ items: [CartItem]) -> [CartItem] {
        items.map { item in
            guard case let .food(picked) = item, picked.provenance == .ownLibrary(foodId: foodId) else { return item }
            return cartItem(lastLoggedGrams: picked.lastLoggedGrams)
        }
    }

    func cartItem(lastLoggedGrams: Double?) -> CartItem {
        .food(SelectedFood(
            ownLibrary: food,
            foodId: foodId,
            defaultServingG: food.defaultServingG,
            lastLoggedGrams: lastLoggedGrams
        ))
    }
}
