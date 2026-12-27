import XCTest

final class FoodUITests: UIJourneyTestCase {

    func test_userWithFood_addsARecentProduct_andSeesItInTheMeal() {
        openWithData()
        openAddToLunch()
        XCTAssertFalse(isInLunch("Chicken breast"))

        tap(button(showing: "Chicken breast"))
        setAmountAndAddToLunch("250")

        waitUntil("Chicken breast, 250 g, stands in Lunch") {
            self.isInLunch("Chicken breast") && self.isInLunch("250\u{00A0}g")
        }
    }

    func test_shopProduct_isFoundOnline_picked_andSeenInTheMeal() {
        openWithData()
        openAddToLunch()

        tap(app.buttons["Search online"])
        type("cheese\n", into: focusedField)
        tap(button(showing: "Сир твердий Гауда 45%"))
        setAmountAndAddToLunch("55")

        waitUntil("The cheese from the shop, 55 g, stands in Lunch") {
            self.isInLunch("Сир твердий Гауда 45%") && self.isInLunch(" · 55\u{00A0}g")
        }
    }

    func test_loggedFood_getsANewAmount_thenIsDeletedInTheEditor() {
        openWithData()

        tap(text("Banana"))
        tap(app.textFields.firstMatch)
        type("275", into: focusedField)
        tap(app.buttons["Save"])
        see(text("275\u{00A0}g"))
        seeGone(app.buttons["Save"])

        tap(text("Banana"))
        tap(app.buttons["Delete"])
        seeGone(text("275\u{00A0}g"))
        see(text("Kcal left"))
    }

    private func openAddToLunch() {
        tap(app.buttons.matching(identifier: "Add").element(boundBy: 1))
        see(app.buttons["Add to Lunch"])
    }

    private func setAmountAndAddToLunch(_ amount: String) {
        tap(button(startingWith: "Next"))
        type(amount, into: focusedField)
        tap(button(startingWith: "Add to Lunch · "))
    }
}
