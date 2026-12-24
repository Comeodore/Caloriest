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

    func test_savedProduct_hasAnUpperCaseUUIDAsItsId() async throws {
        let data = try await makeData()

        let id = try await FoodRepository(data: data).saveCustomFood(.makeMock(name: "Kefir"), uid: uid)

        XCTAssertNotNil(UUID(uuidString: id), "A new product's id is a UUID.")
        XCTAssertEqual(id, id.uppercased(), "Plan, Taken: the id is the upper-case text of the row's UUID.")
        let listed = await data.value(.libraryFoods)
        XCTAssertEqual(listed.map(\.id), [id], "The library names the product by the same id the save answered with.")
    }

    func test_productWithoutMacros_isUnknownInTheStore_andThreeZerosOnTheScreen() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)

        let id = try await foods.saveCustomFood(
            .makeMock(name: "Mystery sauce", per100g: CachedMacros(kcal: 80, p: 0, f: 0, c: 0)),
            uid: uid
        )

        let stored = try await storedRow(id, in: data)
        XCTAssertNil(stored.per100.macros, "Design 4.2: 'Unknown macros are NULL, not 0.'")
        XCTAssertEqual(stored.per100.kcal, 80, "The calories of a product without macros are stored.")
        let shown = try await unwrapped(foods.fetchFood(foodIdPath: id, uid: uid))
        XCTAssertEqual(shown.per100g, CachedMacros(kcal: 80, p: 0, f: 0, c: 0),
                       "AC-11: on the screen the product is three zeros with kcal above 0, which the app shows as '—'.")
    }

    func test_zeroCalorieProduct_keepsKnownZeroMacrosInTheStore() async throws {
        let data = try await makeData()

        let id = try await FoodRepository(data: data).saveCustomFood(
            .makeMock(name: "Water", per100g: .zero),
            uid: uid
        )

        let stored = try await storedRow(id, in: data)
        XCTAssertEqual(stored.per100.macros, Macros(protein: 0, fat: 0, carbs: 0),
                       "An honest 0 kcal 0/0/0 product has known zeros, not unknown macros.")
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
            source: .varus,
            per100: Nutrition(kcal: 240, macros: Macros(protein: 8, fat: 2, carbs: 48))
        ))
        let id = RowID.text(uuid)

        let shown = try await unwrapped(foods.fetchFood(foodIdPath: id, uid: uid))
        XCTAssertEqual(shown.source, .zakaz, "A source the app does not know (varus) is shown as a shop product.")

        try await foods.applyIdentityEdit(foodIdPath: id, name: "Varus rye bread", brand: nil, uid: uid)

        let stored = try await storedRow(id, in: data)
        XCTAssertEqual(stored.source?.rawValue, "varus",
                       "CLAUDE.md: 'a source the app does not know is kept'. Renaming must not rewrite it to zakaz.")
        XCTAssertEqual(stored.name, "Varus rye bread")
    }

    func test_sourceOfANewProduct_isStoredUnderTheStoresName() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)

        let own = try await foods.saveCustomFood(.makeMock(name: "My soup", source: .userCreated), uid: uid)
        let estimate = try await foods.saveCustomFood(.makeMock(name: "Guessed pie", source: .gemini), uid: uid)

        let ownRow = try await storedRow(own, in: data)
        let estimateRow = try await storedRow(estimate, in: data)
        XCTAssertEqual(ownRow.source?.rawValue, "user_created")
        XCTAssertEqual(estimateRow.source?.rawValue, "gemini", "A Gemini estimate stays labelled as one.")
    }

    func test_productWithSlugAndStoredImage_hasTheProxyPicture() async throws {
        let data = try await makeData()
        let uuid = try await data.store.saveProduct(NewProduct(
            name: "Milk 2.5%",
            source: .zakaz,
            catalogSlug: "zakaz-milk-25",
            hasImage: true,
            per100: Nutrition(kcal: 52, macros: Macros(protein: 2.9, fat: 2.5, carbs: 4.7))
        ))

        let shown = try await unwrapped(FoodRepository(data: data).fetchFood(foodIdPath: RowID.text(uuid), uid: uid))

        XCTAssertEqual(shown.imageURL, proxyPicture + "zakaz-milk-25",
                       "CLAUDE.md: the persisted picture is always the stable proxy form /v1/image/{slug}.")
        XCTAssertEqual(shown.slug, "zakaz-milk-25")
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

        XCTAssertNil(shown.imageURL, "A slug alone is no picture: the row must degrade to emoji, never to a broken image.")
        XCTAssertEqual(shown.slug, "zakaz-milk-25", "The link to the catalogue stays.")
    }

    func test_productWithoutSlug_hasNoPicture() async throws {
        let data = try await makeData()
        let uuid = try await data.store.saveProduct(NewProduct(
            name: "My soup",
            hasImage: true,
            per100: Nutrition(kcal: 40, macros: Macros(protein: 2, fat: 1, carbs: 5))
        ))

        let shown = try await unwrapped(FoodRepository(data: data).fetchFood(foodIdPath: RowID.text(uuid), uid: uid))

        XCTAssertNil(shown.imageURL, "Without a catalogue slug there is no /v1/image/{slug} to show.")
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
        XCTAssertNotEqual(shown.imageURL, retailer, "CLAUDE.md: 'direct retailer URLs are display-only'.")
        XCTAssertTrue(shown.imageURL == nil || shown.imageURL == proxyPicture + "zakaz-milk-25",
                      "What is persisted is the proxy form of the product's own slug, or nothing.")
    }

    func test_diaryEntryOfAProductWithPicture_showsTheProxyPicture() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Milk 2.5%", brand: "Farm", slug: "zakaz-milk-25", source: .zakaz, emoji: "🥛",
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
        XCTAssertEqual(entry.name, "Milk 2.5%", "Design 4.2: name, brand, emoji and picture come from the product by a join.")
        XCTAssertEqual(entry.brand, "Farm")
        XCTAssertEqual(entry.emoji, "🥛")
        XCTAssertEqual(entry.foodId, id, "The entry names its product by the same upper-case id.")
        XCTAssertNil(entry.dishId, "An entry of a product is not an entry of a recipe.")
        XCTAssertEqual(entry.day, "2026-12-20", "The day is the ISO text the screens group by.")
        XCTAssertEqual(entry.meal, .snacks)
        XCTAssertEqual(entry.grams, 200)
        let entryId = try XCTUnwrap(entry.id)
        XCTAssertNotNil(UUID(uuidString: entryId), "An entry's id is a UUID.")
        XCTAssertEqual(entryId, entryId.uppercased(), "An entry's id is the upper-case text of its UUID.")
    }

    func test_recipePhotoId_isTheRecipeImageURL_onTheRecipeAndOnItsDiaryEntry() async throws {
        let data = try await makeData()
        let dishes = DishRepository(data: data, images: MockRecipeImageRepository())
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
                       "CLAUDE.md: a recipe photo is https://…/v1/recipe-image/{id} in the app's model.")

        try await FoodRepository(data: data).commitCart(
            items: [.recipe(dishId, grams: 250, logged: CachedMacros(kcal: 250, p: 12.5, f: 5, c: 25), day: "2026-12-20")],
            uid: uid
        )

        let entry = try await unwrapped(entries(on: "2026-12-20", in: data).first)
        XCTAssertEqual(entry.imageURL, photo, "CLAUDE.md: dish photos show on the diary entries of the dish.")
        XCTAssertEqual(entry.dishId, dishId)
        XCTAssertNil(entry.foodId)
        XCTAssertEqual(entry.name, "Borscht")
    }

    func test_weight_isNamedByItsDay() async throws {
        let data = try await makeData()

        try await WeightRepository(data: data).upsert(uid: uid, day: CalendarDay(year: 2026, month: 12, day: 20), kg: 80.4)

        let listed = await data.value(.weights)
        XCTAssertEqual(listed, [WeightEntry(id: "2026-12-20", kg: 80.4, updatedAt: nil)],
                       "Data model: a weight lives at /weights/{YYYY-MM-DD}; its id is its day.")
    }
}
