import CaloriestStore
import Foundation

nonisolated struct SharedRecipes: Equatable {

    enum Standing: String, Decodable {
        case new
        case added
        case yours
    }

    struct Offer: Equatable {
        let standing: Standing
        let dish: Dish
    }

    static let mostInOneLink = 15

    let offers: [Offer]

    var authorName: String? {
        guard let first = offers.first?.dish.authorName, offers.allSatisfy({ $0.dish.authorName == first }) else { return nil }
        return first
    }

    var newCount: Int {
        offers.filter { $0.standing == .new }.count
    }
}

nonisolated extension SharedRecipes: Decodable {

    private enum CodingKeys: CodingKey {
        case recipes
    }

    private struct Row: Decodable {
        let state: Standing
        let recipe: Recipe
        let foods: [CaloriestStore.Food]
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        offers = try container.decode([Row].self, forKey: .recipes).map { row in
            Offer(standing: row.state, dish: Dish(RecipeCard(row.recipe, foods: row.foods)))
        }
    }
}
