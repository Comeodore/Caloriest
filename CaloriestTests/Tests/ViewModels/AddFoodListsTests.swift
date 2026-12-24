@testable import Caloriest
import XCTest

final class AddFoodListsTests: XCTestCase {

    private func food(_ id: String, _ name: String, brand: String? = nil, imageURL: String? = nil) -> Food {
        Food.makeMock(id: id, name: name, brand: brand, imageURL: imageURL)
    }

    private func eaten(_ foodId: String, at meal: Meal) -> DiaryEntry {
        DiaryEntry.makeMock(meal: meal, foodId: foodId)
    }

    private func eatenRecipe(_ dishId: String, at meal: Meal) -> DiaryEntry {
        var entry = DiaryEntry.makeMock(meal: meal, foodId: nil)
        entry.dishId = dishId
        return entry
    }

    private var library: [Food] {
        [
            food("milk", "Молоко 2,5%", brand: "Яготинське"),
            food("kefir", "Кефір 1%"),
            food("bread", "Хліб житній"),
            food("cheese", "Сир твердий"),
            food("egg", "Яйце куряче")
        ]
    }

    func test_recentProducts_areThoseOfThisMeal_newestFirst_eachOnce() {
        let diary = [
            eaten("bread", at: .breakfast),
            eaten("milk", at: .lunch),
            eaten("users/anna/foods/egg", at: .breakfast),
            eaten("bread", at: .breakfast)
        ]

        let lists = AddFoodLists().lists(foods: library, dishes: [], diary: diary, meal: .breakfast)

        XCTAssertEqual(lists.recentProducts.map(\.id), ["bread", "egg"])
    }

    func test_recentProducts_stopAtFive() {
        let foods = (1 ... 7).map { food("f\($0)", "Product \($0)") }
        let diary = (1 ... 7).map { eaten("f\($0)", at: .dinner) }

        let lists = AddFoodLists().lists(foods: foods, dishes: [], diary: diary, meal: .dinner)

        XCTAssertEqual(lists.recentProducts.map(\.id), ["f1", "f2", "f3", "f4", "f5"])
        XCTAssertEqual(lists.restProducts.map(\.id), ["f6", "f7"])
    }

    func test_restProducts_haveEatenOnesFirstByRecency_thenTheLibraryOrder() {
        let diary = [
            eaten("bread", at: .breakfast),
            eaten("egg", at: .lunch),
            eaten("kefir", at: .dinner)
        ]

        let lists = AddFoodLists().lists(foods: library, dishes: [], diary: diary, meal: .breakfast)

        XCTAssertEqual(lists.recentProducts.map(\.id), ["bread"])
        XCTAssertEqual(lists.restProducts.map(\.id), ["egg", "kefir", "milk", "cheese"])
    }

    func test_aProductDeletedFromTheLibrary_isInNoList() {
        let diary = [eaten("gone", at: .breakfast), eaten("milk", at: .breakfast)]

        let lists = AddFoodLists().lists(foods: library, dishes: [], diary: diary, meal: .breakfast)

        XCTAssertEqual(lists.recentProducts.map(\.id), ["milk"])
        XCTAssertEqual(lists.restProducts.map(\.id), ["kefir", "bread", "cheese", "egg"])
    }

    func test_recipes_followTheSameOrder() {
        let dishes = [
            Dish.makeMock(id: "soup", name: "Борщ"),
            Dish.makeMock(id: "salad", name: "Салат"),
            Dish.makeMock(id: "pie", name: "Пиріг")
        ]
        let diary = [eatenRecipe("pie", at: .lunch), eatenRecipe("salad", at: .dinner)]

        let lists = AddFoodLists().lists(foods: [], dishes: dishes, diary: diary, meal: .dinner)

        XCTAssertEqual(lists.recentRecipes.map(\.id), ["salad"])
        XCTAssertEqual(lists.restRecipes.map(\.id), ["pie", "soup"])
    }

    func test_emptyLibrary_givesEmptyLists() {
        let lists = AddFoodLists().lists(foods: [], dishes: [], diary: [], meal: .snacks)

        XCTAssertEqual(lists, AddFoodLists.Lists())
    }

    func test_picturesToWarm_areOfRecentsThenTheFirstTwentyOfTheRest() {
        let foods = (1 ... 30).map { food("f\($0)", "Product \($0)", imageURL: "https://example.test/\($0).jpg") }
        let diary = [eaten("f30", at: .breakfast)]

        let lists = AddFoodLists().lists(foods: foods, dishes: [], diary: diary, meal: .breakfast)

        XCTAssertEqual(lists.warmTargets.count, 21)
        XCTAssertEqual(lists.warmTargets.first?.absoluteString, "https://example.test/30.jpg")
        XCTAssertEqual(lists.warmTargets.last?.absoluteString, "https://example.test/20.jpg")
    }

    func test_lists_followAChangedMeal_andAChangedLibrary() {
        let cache = AddFoodLists()
        let diary = [eaten("bread", at: .breakfast), eaten("egg", at: .lunch)]

        XCTAssertEqual(cache.lists(foods: library, dishes: [], diary: diary, meal: .breakfast).recentProducts.map(\.id), ["bread"])
        XCTAssertEqual(cache.lists(foods: library, dishes: [], diary: diary, meal: .lunch).recentProducts.map(\.id), ["egg"])

        var renamed = library
        renamed[2].name = "Хліб білий"

        XCTAssertEqual(cache.lists(foods: renamed, dishes: [], diary: diary, meal: .breakfast).recentProducts.map(\.name), ["Хліб білий"])
    }

    func test_hits_areTheMatchingProducts_inTheLibraryOrder() {
        let hits = AddFoodLists().hits(for: "р", foods: library, dishes: [])

        XCTAssertEqual(hits.products.map(\.id), ["kefir", "cheese", "egg"])
        XCTAssertEqual(hits.shownProducts.map(\.id), ["kefir", "cheese", "egg"])
    }

    func test_hits_matchTheBrandToo_andEveryWord() {
        let cache = AddFoodLists()

        XCTAssertEqual(cache.hits(for: "яготинське мол", foods: library, dishes: []).products.map(\.id), ["milk"])
        XCTAssertEqual(cache.hits(for: "яготинське кефір", foods: library, dishes: []).products.map(\.id), [])
    }

    func test_emptyQuery_hasNoHits() {
        let hits = AddFoodLists().hits(for: "  ", foods: library, dishes: [])

        XCTAssertEqual(hits, AddFoodLists.Hits())
    }

    func test_shownHits_keepTheLastFoundOnes_whenNothingMatches() {
        let cache = AddFoodLists()

        _ = cache.hits(for: "мол", foods: library, dishes: [])
        let none = cache.hits(for: "молq", foods: library, dishes: [])

        XCTAssertEqual(none.products, [])
        XCTAssertEqual(none.shownProducts.map(\.id), ["milk"])

        let erased = cache.hits(for: "", foods: library, dishes: [])

        XCTAssertEqual(erased.products, [])
        XCTAssertEqual(erased.shownProducts.map(\.id), ["milk"])
    }

    func test_recipeHits_matchByName() {
        let dishes = [Dish.makeMock(id: "soup", name: "Борщ"), Dish.makeMock(id: "salad", name: "Салат")]

        let hits = AddFoodLists().hits(for: "сал", foods: library, dishes: dishes)

        XCTAssertEqual(hits.recipes.map(\.id), ["salad"])
        XCTAssertEqual(hits.shownRecipes.map(\.id), ["salad"])
        XCTAssertEqual(hits.products, [])
    }

    func test_hits_showARenamedProduct_andDropADeletedOne_withTheSameQuery() {
        let cache = AddFoodLists()
        _ = cache.hits(for: "мол", foods: library, dishes: [])

        var renamed = library
        renamed[0].name = "Молоко 3,2%"

        XCTAssertEqual(cache.hits(for: "мол", foods: renamed, dishes: []).shownProducts.map(\.name), ["Молоко 3,2%"])

        let deleted = Array(library.dropFirst())

        XCTAssertEqual(cache.hits(for: "мол", foods: deleted, dishes: []).products, [])
    }
}
