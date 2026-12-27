import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class StoredRowMappingTests: LocalStoreTestCase {

    private let proxyPicture = "https://caloriest-api.comeodore.services/v1/image/"
    private let recipePicture = "https://caloriest-api.comeodore.services/v1/recipe-image/"

    private func storedRow(_ id: String, in data: LocalData) async throws -> CaloriestStore.Food {
        let uuid = try XCTUnwrap(RowID.uuid(id), "The repository must answer with a row id.")
        return try await unwrapped(data.store.read(.product(uuid)), "The saved product must be in the store.")
    }

    func test_entryOfAProductWithoutMacros_isUnknownInTheStore_andThreeZerosOnTheScreen() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Mystery sauce", per100g: CachedMacros(kcal: 80, p: 0, f: 0, c: 0)),
            uid: uid
        )

        try await foods.commitCart(
            items: [.library(id, grams: 50, logged: CachedMacros(kcal: 40, p: 0, f: 0, c: 0), day: "2026-12-20")],
            uid: uid
        )

        let lines = try await data.store.read(.day(CaloriestStore.CalendarDay(year: 2026, month: 12, day: 20)))
        XCTAssertNil(lines.first?.entry.nutrition.macros, "The entry of a product without macros has no macros in the store.")
        let shown = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(shown.first?.cachedMacros, CachedMacros(kcal: 40, p: 0, f: 0, c: 0),
                       "On the screen the entry keeps its kcal and shows '—' for the macros (three zeros).")
    }

    func test_sourceTheAppDoesNotKnow_isShownAsZakaz_andKeptInTheStore() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let uuid = try await data.store.saveProduct(NewProduct(
            name: "Varus bread",
            source: CaloriestStore.FoodSource(rawValue: "varus"),
            per100: Nutrition(kcal: 240, macros: Macros(protein: 8, fat: 2, carbs: 48))
        ))
        let id = RowID.text(uuid)

        let shown = try await unwrapped(foods.fetchFood(foodIdPath: id, uid: uid))
        XCTAssertEqual(shown.source, .zakaz, "A source the app does not know (varus) is shown as a shop product.")

        let renamed = ProductEdit(name: "Varus rye bread", brand: nil, isLiquid: false, per100g: shown.per100g, defaultServingG: nil)
        try await foods.updateProduct(foodIdPath: id, to: renamed, updatesPastEntries: false, uid: uid)

        let stored = try await storedRow(id, in: data)
        XCTAssertEqual(stored.source?.rawValue, "varus",
                       "A source the app does not know is kept. Renaming must not rewrite it to zakaz.")
        XCTAssertEqual(stored.name, "Varus rye bread")
    }

    func test_productWithSlugButNoStoredImage_hasNoPicture() async throws {
        let data = try await makeData()
        let uuid = try await data.store.saveProduct(NewProduct(
            name: "Milk 2.5%",
            source: .zakaz,
            catalogSlug: "zakaz-milk-25",
            hasImage: false,
            per100: Nutrition(kcal: 52, macros: Macros(protein: 2.9, fat: 2.5, carbs: 4.7))
        ))

        let shown = try await unwrapped(FoodRepository(data: data).fetchFood(foodIdPath: RowID.text(uuid), uid: uid))

        XCTAssertNil(shown.imageURL, "A slug alone is no picture: the row shows no picture, never a broken one.")
        XCTAssertEqual(shown.slug, "zakaz-milk-25", "The link to the catalogue stays.")
    }

    func test_appProductWithProxyPicture_keepsItThroughTheStore() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)

        let id = try await foods.saveCustomFood(
            .makeMock(name: "Milk 2.5%", slug: "zakaz-milk-25", source: .zakaz, imageURL: proxyPicture + "zakaz-milk-25"),
            uid: uid
        )

        let stored = try await storedRow(id, in: data)
        XCTAssertTrue(stored.hasImage, "A product saved with its proxy picture has a stored image.")
        XCTAssertEqual(stored.catalogSlug, "zakaz-milk-25")
        let shown = try await unwrapped(foods.fetchFood(foodIdPath: id, uid: uid))
        XCTAssertEqual(shown.imageURL, proxyPicture + "zakaz-milk-25", "The picture is read back as the same proxy URL.")
    }

    func test_retailerPicture_isNeverPersisted() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let retailer = "https://img.zakaz.ua/milk-25.jpg"

        let id = try await foods.saveCustomFood(
            .makeMock(name: "Milk 2.5%", slug: "zakaz-milk-25", source: .zakaz, imageURL: retailer),
            uid: uid
        )

        let shown = try await unwrapped(foods.fetchFood(foodIdPath: id, uid: uid))
        XCTAssertNotEqual(shown.imageURL, retailer, "Direct retailer URLs are display-only.")
        XCTAssertTrue(shown.imageURL == nil || shown.imageURL == proxyPicture + "zakaz-milk-25",
                      "What is persisted is the proxy form of the product's own slug, or nothing.")
    }

    func test_diaryEntryOfAProductWithPicture_showsTheProxyPicture() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Milk 2.5%", brand: "Farm", slug: "zakaz-milk-25", source: .zakaz,
                      imageURL: proxyPicture + "zakaz-milk-25"),
            uid: uid
        )

        try await foods.commitCart(
            items: [.library(id, grams: 200, logged: CachedMacros(kcal: 104, p: 5.8, f: 5, c: 9.4), meal: .snacks,
                             day: "2026-12-20")],
            uid: uid
        )

        let entry = try await unwrapped(entries(on: "2026-12-20", in: data).first)
        XCTAssertEqual(entry.imageURL, proxyPicture + "zakaz-milk-25", "The diary row shows its product's proxy picture.")
        XCTAssertEqual(entry.name, "Milk 2.5%", "Name, brand and picture come from the product by a join.")
        XCTAssertEqual(entry.brand, "Farm")
        XCTAssertEqual(entry.foodId, id, "The entry names its product by the same upper-case id.")
        XCTAssertNil(entry.dishId, "An entry of a product is not an entry of a recipe.")
        XCTAssertEqual(entry.meal, .snacks)
        XCTAssertEqual(entry.grams, 200)
        let entryId = try XCTUnwrap(entry.id)
        XCTAssertNotNil(UUID(uuidString: entryId), "An entry's id is a UUID.")
        XCTAssertEqual(entryId, entryId.uppercased(), "An entry's id is the upper-case text of its UUID.")
    }

    func test_recipePhotoId_isTheRecipeImageURL_onTheRecipeAndOnItsDiaryEntry() async throws {
        let data = try await makeData()
        let dishes = DishRepository(data: data)
        let photo = recipePicture + "abc_123-XY"

        let dishId = try await dishes.saveDishUpsertingIngredients(
            dish: .makeMock(id: nil, name: "Borscht", imageURL: photo),
            history: [],
            uid: uid
        )

        let uuid = try XCTUnwrap(RowID.uuid(dishId))
        let card = try await unwrapped(data.store.read(.recipe(uuid)))
        XCTAssertEqual(card.recipe.photoId, "abc_123-XY", "The store keeps the photo's id, not its URL.")
        let listed = await data.value(.recipes)
        XCTAssertEqual(listed.first?.imageURL, photo,
                       "A recipe photo is https://…/v1/recipe-image/{id} in the app's model.")

        try await FoodRepository(data: data).commitCart(
            items: [.recipe(dishId, grams: 250, logged: CachedMacros(kcal: 250, p: 12.5, f: 5, c: 25), day: "2026-12-20")],
            uid: uid
        )

        let entry = try await unwrapped(entries(on: "2026-12-20", in: data).first)
        XCTAssertEqual(entry.imageURL, photo, "Dish photos show on the diary entries of the dish.")
        XCTAssertEqual(entry.dishId, dishId)
        XCTAssertNil(entry.foodId)
        XCTAssertEqual(entry.name, "Borscht")
    }
}
