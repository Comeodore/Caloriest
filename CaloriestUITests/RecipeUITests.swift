import XCTest

final class RecipeUITests: UIJourneyTestCase {

    private static let serverThatIsDown = "http://127.0.0.1:9"

    func test_newRecipe_isBuilt_opened_andAddedToTheDiary() {
        openWithData()
        tap(app.tabBars.buttons["Recipes"])
        tap(app.buttons["New recipe"])

        type("Porridge", into: focusedField)
        addBananaAndSave()

        tap(text("Porridge"))
        tap(app.buttons["Add to diary"])
        tap(app.buttons["Lunch"])
        see(app.buttons["Added to Lunch"])

        tap(app.navigationBars.buttons.firstMatch)
        tap(app.tabBars.buttons["Calories"])
        waitUntil("The recipe stands in Lunch") { self.isInLunch("Porridge") }
    }

    func test_recipeBuiltWhileAddingFood_staysOpenForItsPhoto_andSaysWhenThePhotoWasNotSent() {
        openWithData(api: Self.serverThatIsDown)
        tap(app.buttons.matching(identifier: "Add").element(boundBy: 1))
        see(app.buttons["Add to Lunch"])
        tap(app.buttons.matching(identifier: "Recipes").element(boundBy: 1))
        tap(app.buttons["New recipe"])

        type("Porridge", into: focusedField)
        tap(button(startingWith: "Add photo"))
        tap(app.buttons["Choose from Library"])
        tap(app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo, '")).firstMatch)
        see(text("Didn't upload — tap for options"))
        addBananaAndSave()

        see(text("Saved without the photo"))
        see(button(showing: "Porridge"))
    }

    private func addBananaAndSave() {
        tap(app.buttons["Next"])
        tap(app.buttons["Add ingredients"])
        tap(button(showing: "Banana"))
        tap(app.buttons["Add 1 ingredient"])
        type("300", into: focusedField)
        tap(app.buttons["Next"])
        tap(app.buttons["Save recipe"])
    }
}
