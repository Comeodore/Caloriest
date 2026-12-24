import Foundation

final nonisolated class AddFoodLists {

    nonisolated struct Lists: Equatable {
        var recentProducts: [Food] = []
        var restProducts: [Food] = []
        var recentRecipes: [Dish] = []
        var restRecipes: [Dish] = []
        var warmTargets: [URL] = []
    }

    nonisolated struct Hits: Equatable {
        var products: [Food] = []
        var recipes: [Dish] = []
        var shownProducts: [Food] = []
        var shownRecipes: [Dish] = []
    }

    private nonisolated struct ListsInput: Equatable {
        let foods: [Food]
        let dishes: [Dish]
        let diary: [DiaryEntry]
        let meal: Meal
    }

    private nonisolated struct Library: Equatable {
        let foods: [Food]
        let dishes: [Dish]
    }

    static let recentCap = 5
    static let warmCap = 20

    private var listsInput: ListsInput?
    private var lists = Lists()
    private var library: Library?
    private var foldedFoods: [String] = []
    private var foldedDishes: [String] = []
    private var hitsQuery: String?
    private var hits = Hits()

    func lists(foods: [Food], dishes: [Dish], diary: [DiaryEntry], meal: Meal) -> Lists {
        let input = ListsInput(foods: foods, dishes: dishes, diary: diary, meal: meal)
        guard input != listsInput else { return lists }
        listsInput = input
        let mealEntries = diary.filter { $0.meal == meal }
        let recentProducts = Self.recent(foods, ids: mealEntries.compactMap(\.foodId), id: \.id)
        let restProducts = Self.rest(foods, after: recentProducts, usedIds: diary.compactMap(\.foodId), id: \.id)
        let recentRecipes = Self.recent(dishes, ids: mealEntries.compactMap(\.dishId), id: \.id)
        lists = Lists(
            recentProducts: recentProducts,
            restProducts: restProducts,
            recentRecipes: recentRecipes,
            restRecipes: Self.rest(dishes, after: recentRecipes, usedIds: diary.compactMap(\.dishId), id: \.id),
            warmTargets: FoodImagePrefetcher.imageURLs(from: recentProducts + restProducts.prefix(Self.warmCap))
        )
        return lists
    }

    func hits(for query: String, foods: [Food], dishes: [Dish]) -> Hits {
        let current = Library(foods: foods, dishes: dishes)
        if current != library {
            library = current
            foldedFoods = foods.map { SearchQuery.folded([$0.name, $0.brand]) }
            foldedDishes = dishes.map { SearchQuery.folded([$0.name]) }
            hitsQuery = nil
        }
        guard query != hitsQuery else { return hits }
        hitsQuery = query
        let wanted = SearchQuery(query)
        hits.products = Self.matching(foods, folded: foldedFoods, wanted: wanted)
        hits.recipes = Self.matching(dishes, folded: foldedDishes, wanted: wanted)
        if !hits.products.isEmpty {
            hits.shownProducts = hits.products
        }
        if !hits.recipes.isEmpty {
            hits.shownRecipes = hits.recipes
        }
        return hits
    }

    private static func matching<T>(_ items: [T], folded: [String], wanted: SearchQuery) -> [T] {
        guard !wanted.isEmpty else { return [] }
        return zip(items, folded).compactMap { item, text in
            wanted.matches(folded: text) ? item : nil
        }
    }

    private static func recent<T>(_ items: [T], ids: [String], id: (T) -> String?) -> [T] {
        var ordered: [T] = []
        var seen = Set<String>()
        for path in ids {
            let wanted = bareId(path)
            guard !wanted.isEmpty, !seen.contains(wanted), let item = items.first(where: { id($0) == wanted }) else {
                continue
            }
            seen.insert(wanted)
            ordered.append(item)
            if ordered.count >= recentCap { break }
        }
        return ordered
    }

    private static func rest<T>(_ items: [T], after recent: [T], usedIds: [String], id: (T) -> String?) -> [T] {
        let recentIds = Set(recent.compactMap(id))
        let candidates = items.filter { item in
            guard let itemId = id(item) else { return true }
            return !recentIds.contains(itemId)
        }
        let rank = recencyRank(usedIds)
        return candidates.enumerated().sorted { lhs, rhs in
            let lhsRank = id(lhs.element).flatMap { rank[$0] }
            let rhsRank = id(rhs.element).flatMap { rank[$0] }
            switch (lhsRank, rhsRank) {
            case let (l?, r?): return l < r
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return lhs.offset < rhs.offset
            }
        }
        .map(\.element)
    }

    private static func recencyRank(_ paths: [String]) -> [String: Int] {
        var rank: [String: Int] = [:]
        var next = 0
        for path in paths {
            let id = bareId(path)
            guard !id.isEmpty, rank[id] == nil else { continue }
            rank[id] = next
            next += 1
        }
        return rank
    }

    private static func bareId(_ path: String) -> String {
        path.contains("/") ? String(path.split(separator: "/").last ?? "") : path
    }
}
