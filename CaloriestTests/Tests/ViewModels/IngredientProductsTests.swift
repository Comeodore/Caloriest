import XCTest
@testable import Caloriest

@MainActor
final class IngredientProductsTests: BaseTestCase {

    private let rice = Food.makeMock(
        name: "Рис басматі", brand: "Жменька", barcode: "04820000000001",
        per100g: CachedMacros(kcal: 350, p: 7, f: 1, c: 78), source: .silpo
    )

    func test_ownProducts_areFoundByWordsInAnyOrder() {
        let vm = IngredientSelectionViewModel()
        vm.query = "жменька рис"
        let listing = vm.listing(history: [.makeMock(name: "Salt")], foods: [rice], draftRows: [])

        XCTAssertTrue(listing.recent.isEmpty)
        XCTAssertEqual(listing.products.map(\.name), ["Рис басматі"])
    }

    func test_productKnownAsIngredient_isListedOnce() {
        let sameName = Ingredient.makeMock(id: "1", name: "рис  басматі", brand: "ЖМЕНЬКА")
        let sameBarcode = Ingredient.makeMock(id: "2", name: "My rice", barcode: "04820000000001")

        for known in [sameName, sameBarcode] {
            let listing = IngredientSelectionViewModel().listing(history: [known], foods: [rice], draftRows: [])
            XCTAssertEqual(listing.recent.count, 1)
            XCTAssertTrue(listing.products.isEmpty)
        }
    }

    func test_ingredientOfTheRecipe_isFoundAsAlreadyThere() {
        let draft = RecipeDraftViewModel(
            dishRepository: MockDishRepository(),
            imageRepository: MockRecipeImageRepository()
        )
        draft.appendIngredients([Ingredient(food: rice)])
        let vm = IngredientSelectionViewModel()

        XCTAssertTrue(vm.listing(history: [], foods: [rice], draftRows: draft.rows).isEmpty)

        vm.query = "рис"
        let listing = vm.listing(history: [], foods: [rice], draftRows: draft.rows)
        XCTAssertTrue(listing.products.isEmpty)
        XCTAssertEqual(listing.inRecipe.map(\.rowId), draft.rows.map(\.rowId))
    }

    func test_tickedProduct_isAdded_evenWhenTheSearchHidesIt() {
        let vm = IngredientSelectionViewModel()
        vm.toggle(Ingredient(food: rice))
        vm.query = "milk"

        XCTAssertEqual(
            vm.listing(history: [], foods: [rice], draftRows: []).selected.map(\.name),
            ["Рис басматі"]
        )
    }

    func test_ownProduct_becomesAnIngredientWithItsNumbers() {
        let stored = Ingredient(food: rice)

        XCTAssertEqual(stored.name, "Рис басматі")
        XCTAssertEqual(stored.brand, "Жменька")
        XCTAssertEqual(stored.barcode, "04820000000001")
        XCTAssertEqual(stored.per100g, rice.per100g)
        XCTAssertEqual(stored.source, .silpo)
    }
}
