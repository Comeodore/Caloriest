import Foundation

struct IngredientPicks {

    var found: [Ingredient] = []
    var hasTicked = false
    var alreadyAddedName: String?
    private(set) var filterResetToken = 0

    mutating func add(_ ingredient: Ingredient) {
        if !found.contains(where: { $0.identity.matches(ingredient.identity) }) {
            found.insert(ingredient, at: 0)
        }
        filterResetToken += 1
    }

    mutating func adopt(_ stored: Ingredient, replacing identity: IngredientIdentity) {
        guard stored.id?.trimmedNonEmpty != nil else { return }
        guard let index = found.firstIndex(where: { $0.id == nil && $0.identity.matches(identity) }) else { return }
        found[index] = stored
    }
}
