import Foundation

struct ProductHistory {

    let foods: [Food]
    let entries: [DiaryEntry]

    func lastGrams(foodId: String) -> Double? {
        entries.first { Self.bareId($0.foodId) == foodId }?.grams
    }

    func lastGrams(dishId: String) -> Double? {
        entries.first { Self.bareId($0.dishId) == dishId }?.grams
    }

    func remembering(_ item: CartItem) -> CartItem {
        guard case let .food(picked) = item, let own = ownFood(for: picked), let foodId = own.id else { return item }
        return SavedProduct(foodId: foodId, food: own)
            .cartItem(lastLoggedGrams: picked.lastLoggedGrams ?? lastGrams(foodId: foodId))
    }

    static func bareId(_ path: String?) -> String? {
        path?.split(separator: "/").last.map(String.init)
    }

    private func ownFood(for picked: SelectedFood) -> Food? {
        switch picked.provenance {
        case let .ownLibrary(foodId):
            foods.first { $0.id == foodId }
        case let .remote(slug, barcode):
            OwnProducts(foods: foods).match(barcode: barcode, slug: slug)
        }
    }
}
