@testable import CaloriestStore
import XCTest

final class EmojiReportTests: StoreTestCase {

    private func sentProduct(_ name: String = "Milk", emoji: String? = "🥛") async throws -> UUID {
        let id = try await store.saveProduct(NewProduct(name: name, emoji: emoji, per100: nutrition(60)))
        let report = try await client.sendChanges()
        XCTAssertEqual(report.stop, .finished, "The fixture: the product is on the server before the action under test.")
        return id
    }

    private func sentRecipe(of product: UUID, grams: Double = 50) async throws -> (id: UUID, line: UUID) {
        let id = try await store.saveRecipe(RecipeDraft(name: "Soup", emoji: "🍲", ingredients: [
            .init(item: .product(product), grams: grams)
        ]))
        let report = try await client.sendChanges()
        XCTAssertEqual(report.stop, .finished, "The fixture: the recipe is on the server before the action under test.")
        let card = try await store.read(.recipe(id))
        return try (id, XCTUnwrap(card?.lines.first?.id, "The fixture: the saved recipe has one ingredient."))
    }

    private func fromTheCatalog(hasImage: Bool) -> NewProduct {
        NewProduct(name: "Milk", source: .zakaz, catalogSlug: "zakaz-milk", hasImage: hasImage, per100: nutrition(60))
    }

    private func assertNothingWaits(file: StaticString = #filePath, line: UInt = #line) async throws {
        let unsent = try await unsent()
        XCTAssertEqual(unsent, 0, "The run sent the whole queue, so its report speaks of the action under test.", file: file, line: line)
    }

    func testANewRecipeLeavesItsEmojiToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct()

        try await store.saveRecipe(RecipeDraft(name: "Soup", ingredients: [.init(item: .product(milk), grams: 50)]))
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji, "Decisions: the report is set by an inserted recipe (AC-3).")
        try await assertNothingWaits()
    }

    func testANewRecipeWithANewProductAsIngredientLeavesItsEmojiToTheServer() async throws {
        try await signIn()

        try await store.saveRecipe(RecipeDraft(name: "Toast", ingredients: [
            .init(item: .newProduct(product("Bread")), grams: 50)
        ]))
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji, "Decisions: the report is set by an inserted recipe, also when its product is new (AC-3).")
        try await assertNothingWaits()
    }

    func testANewRecipeThatAlreadyHasAnEmojiStillLeavesItToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct()

        try await store.saveRecipe(RecipeDraft(name: "Soup", emoji: "🍲", ingredients: [.init(item: .product(milk), grams: 50)]))
        let report = try await client.sendChanges()

        XCTAssertTrue(report.expectsEmoji,
                      "Why: a recipe ALWAYS gets the server's pick. Decisions: an inserted recipe sets the report, " +
                          "and an imported one that came with an emoji is corrected by the server when it differs.")
    }

    func testARenamedRecipeLeavesItsEmojiToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct()
        let soup = try await sentRecipe(of: milk)

        try await store.saveRecipe(RecipeDraft(id: soup.id, name: "Cream soup", emoji: "🍲", ingredients: [
            .init(id: soup.line, item: .product(milk), grams: 50)
        ]))
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji, "Decisions: the report is set by a recipe updated in its name.")
        try await assertNothingWaits()
    }

    func testARecipeWhoseIngredientChangedOnlyInGramsLeavesItsEmojiToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct()
        let soup = try await sentRecipe(of: milk, grams: 50)

        try await store.saveRecipe(RecipeDraft(id: soup.id, name: "Soup", emoji: "🍲", ingredients: [
            .init(id: soup.line, item: .product(milk), grams: 60)
        ]))
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji,
                      "Decisions: the report is set by a recipe updated in its ingredients; the pick follows the heaviest ones.")
        try await assertNothingWaits()
    }

    func testARecipeThatGotAnotherIngredientLeavesItsEmojiToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct()
        let flour = try await sentProduct("Flour", emoji: "🌾")
        let soup = try await sentRecipe(of: milk)

        try await store.saveRecipe(RecipeDraft(id: soup.id, name: "Soup", emoji: "🍲", ingredients: [
            .init(id: soup.line, item: .product(milk), grams: 50), .init(item: .product(flour), grams: 200)
        ]))
        let report = try await client.sendChanges()

        XCTAssertTrue(report.expectsEmoji, "Decisions: the report is set by a recipe updated in its ingredients.")
    }

    func testARecipeEditThatSendsItsLinesAnewLeavesItsEmojiToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct()
        let soup = try await sentRecipe(of: milk, grams: 50)

        try await store.saveRecipe(RecipeDraft(id: soup.id, name: "Soup", description: "Boil it.", ingredients: [
            .init(item: .product(milk), grams: 50)
        ]))
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji,
                      "Decisions: an edit that sends its ingredient lines anew (new ids, as the app does) is a recipe " +
                          "updated in its ingredients, so it asks once more, also when only the description changed.")
        try await assertNothingWaits()
    }

    func testARecipeChangedOnlyInItsDescriptionAndCookedWeightLeavesNoEmojiToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct()
        let soup = try await sentRecipe(of: milk)

        try await store.saveRecipe(RecipeDraft(
            id: soup.id, name: "Soup", description: "Boil it.", emoji: "🍲", cookedWeightG: 700,
            ingredients: [.init(id: soup.line, item: .product(milk), grams: 50)]
        ))
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertFalse(report.expectsEmoji,
                       "Decisions: a recipe sets the report when it is updated in its name or ingredients, and AC-7: " +
                           "a save that cannot get an emoji from the server asks nothing more.")
        try await assertNothingWaits()
    }

    func testANewProductWithoutEmojiAndWithoutPictureLeavesItsEmojiToTheServer() async throws {
        try await signIn()

        _ = try await addProduct("Milk")
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji, "Decisions: the report is set by an inserted product without emoji and picture (AC-4).")
        try await assertNothingWaits()
    }

    func testANewProductWithACatalogSlugButNoPictureLeavesItsEmojiToTheServer() async throws {
        try await signIn()

        _ = try await store.saveProduct(fromTheCatalog(hasImage: false))
        let report = try await client.sendChanges()

        XCTAssertTrue(report.expectsEmoji,
                      "Why: a product gets a pick while it has neither an emoji nor a picture; a slug alone is no picture (AC-4).")
    }

    func testANewProductWithAnEmojiLeavesNothingToTheServer() async throws {
        try await signIn()

        _ = try await store.saveProduct(NewProduct(name: "Milk", emoji: "🥛", per100: nutrition(60)))
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertFalse(report.expectsEmoji, "AC-7: a product that has an emoji asks nothing more.")
        try await assertNothingWaits()
    }

    func testANewProductWithAPictureLeavesNothingToTheServer() async throws {
        try await signIn()

        let id = try await store.saveProduct(fromTheCatalog(hasImage: true))
        let report = try await client.sendChanges()

        let saved = try await store.read(.product(id))
        XCTAssertEqual(saved?.hasImage, true, "The fixture: the product has a picture.")
        XCTAssertNil(saved?.emoji, "The fixture: the product has no emoji.")
        XCTAssertEqual(report.stop, .finished)
        XCTAssertFalse(report.expectsEmoji, "AC-7: a product that has a picture asks nothing more.")
        try await assertNothingWaits()
    }

    func testARenamedProductLeavesItsEmojiToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct(emoji: nil)

        try await store.renameProduct(milk, name: "Oat milk", brand: nil)
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji, "Decisions: the report is set by a product updated in its name.")
        try await assertNothingWaits()
    }

    func testARenamedProductThatHasAnEmojiStillSetsTheReport() async throws {
        try await signIn()
        let milk = try await sentProduct(emoji: "🥛")

        try await store.renameProduct(milk, name: "Oat milk", brand: nil)
        let report = try await client.sendChanges()

        XCTAssertTrue(report.expectsEmoji,
                      "Decisions: a product updated in its name sets the report; the update does not say whether " +
                          "the row has an emoji, and one request that answers 204 costs nothing.")
    }

    func testAProductWithANewBrandLeavesItsEmojiToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct(emoji: nil)

        try await store.renameProduct(milk, name: "Milk", brand: "Farm")
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji, "Decisions: the report is set by a product updated in its brand.")
        try await assertNothingWaits()
    }

    func testAProductChangedOnlyInItsServingLeavesNothingToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct(emoji: nil)

        try await store.setServing(of: milk, grams: 180)
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertFalse(report.expectsEmoji,
                       "Decisions: a product sets the report when it is updated in its name or brand; AC-7: another " +
                           "save asks nothing more.")
        try await assertNothingWaits()
    }

    func testADiaryEntryOfAnExistingProductLeavesNothingToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct(emoji: nil)

        try await log(milk)
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertFalse(report.expectsEmoji, "AC-7: a diary entry cannot get an emoji from the server and asks nothing more.")
        try await assertNothingWaits()
    }

    func testAWeightLeavesNothingToTheServer() async throws {
        try await signIn()

        try await store.saveWeight(80, on: today)
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertFalse(report.expectsEmoji, "AC-7: a weight cannot get an emoji from the server and asks nothing more.")
        try await assertNothingWaits()
    }

    func testARefreshWithNothingToSendLeavesNothingToTheServer() async throws {
        try await signIn()

        let report = try await client.refresh()

        XCTAssertEqual(report, SyncReport(stop: .finished),
                       "AC-7: a run that sent nothing asks nothing more, and a report says so unless it is told otherwise.")
        XCTAssertFalse(report.expectsEmoji)
    }

    func testARunWithNothingToSendLeavesNothingToTheServer() async throws {
        try await signIn()

        let report = try await client.sendChanges()

        XCTAssertFalse(report.expectsEmoji, "AC-7: a run that sent nothing asks nothing more.")
    }

    func testTheReportSpeaksOnlyOfItsOwnRun() async throws {
        try await signIn()
        _ = try await addProduct("Milk")
        let first = try await client.sendChanges()
        XCTAssertTrue(first.expectsEmoji, "The fixture: a run that sent a product without emoji and picture.")

        let afterSend = try await client.sendChanges()
        let afterRefresh = try await client.refresh()

        XCTAssertFalse(afterSend.expectsEmoji,
                       "AC-5: one question per accepted save. The next run applied nothing, so it expects nothing.")
        XCTAssertFalse(afterRefresh.expectsEmoji,
                       "AC-5: the question itself (a download) must not ask for another question.")
    }

    func testARecipeSavedOfflineSetsTheReportOnlyOnTheRunThatSendsIt() async throws {
        try await signIn()
        let milk = try await sentProduct()
        network.goOffline(true)

        try await store.saveRecipe(RecipeDraft(name: "Soup", ingredients: [.init(item: .product(milk), grams: 50)]))
        let offline = try await client.sendChanges()

        XCTAssertEqual(offline.stop, .unavailable, "The fixture: the server could not be reached.")
        XCTAssertFalse(offline.expectsEmoji,
                       "AC-6: offline no question is asked. Nothing was applied, so the server chooses nothing yet.")
        let waiting = try await unsent()
        XCTAssertEqual(waiting, 1, "The recipe still waits to be sent.")

        network.goOffline(false)
        let online = try await client.sendChanges()

        XCTAssertEqual(online.stop, .finished)
        XCTAssertTrue(online.expectsEmoji, "AC-3: the run that the server applied the recipe in expects its emoji.")
        try await assertNothingWaits()
    }

    func testARecipeTheServerRefusedLeavesNothingToTheServer() async throws {
        try await signIn()
        let milk = try await sentProduct()

        try await store.saveRecipe(RecipeDraft(name: " ", ingredients: [.init(item: .product(milk), grams: 50)]))
        let report = try await client.sendChanges()

        XCTAssertEqual(report.undone, [.recipe], "The fixture: the server refused the recipe.")
        XCTAssertFalse(report.expectsEmoji,
                       "The report is set by a change the server APPLIED; a refused recipe gets no emoji (AC-7).")
    }

    func testOneRunThatSendsSeveralChangesExpectsAnEmojiWhenOneOfThemDoes() async throws {
        try await signIn()
        let milk = try await sentProduct()

        try await store.saveWeight(80, on: today)
        try await store.saveRecipe(RecipeDraft(name: "Soup", ingredients: [.init(item: .product(milk), grams: 50)]))
        try await log(milk)
        try await store.saveWeight(81, on: today)
        let report = try await client.sendChanges()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji,
                      "AC-5: several saves sent in one run lead to one report that expects an emoji, wherever the " +
                          "recipe stands in the queue.")
        try await assertNothingWaits()
    }

    func testARefreshThatSendsAWaitingRecipeExpectsItsEmoji() async throws {
        try await signIn()
        let milk = try await sentProduct()

        try await store.saveRecipe(RecipeDraft(name: "Soup", ingredients: [.init(item: .product(milk), grams: 50)]))
        let report = try await client.refresh()

        XCTAssertEqual(report.stop, .finished)
        XCTAssertTrue(report.expectsEmoji,
                      "AC-6: the return of the network asks with a refresh; when that run sends the waiting recipe, " +
                          "the server's pick is still to come.")
    }
}
