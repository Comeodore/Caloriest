import XCTest

final class MeasurementsUITests: UIJourneyTestCase {

    func test_measurementsOfToday_openAsADay_andLeaveTheTabOnlyWhenTheDeletionIsNotUndone() {
        openWithData()
        tap(app.tabBars.buttons["Weight"])
        openAndCloseTheWeightHistory()
        tap(app.buttons["Add measurements"])

        see(app.buttons["Save"])
        tap(text("Waist"))
        type("88", into: focusedField)
        tap(app.buttons["Next"])
        type("101", into: focusedField)
        tap(app.buttons["Save"])
        seeGone(app.buttons["Save"])

        bringAboveTheTabBar(text("Today"))
        tap(button(startingWith: "Measurements"))
        seeGone(text("Today"))
        tap(button(startingWith: "Measurements"))
        tap(text("Today"))
        see(button(showing: "101\u{00A0}cm"))
        tap(button(showing: "88\u{00A0}cm"))
        see(app.navigationBars["Waist"])
        see(text("History"))
        goBack()

        tap(app.buttons["Edit"])
        tap(text("Neck"))
        type("38", into: focusedField)
        tap(app.buttons["Save"])
        seeGone(app.buttons["Save"])
        see(button(showing: "38\u{00A0}cm"))
        goBack()

        swipeToDelete(text("Today"))
        see(text("Deleted “Today”"))
        tap(app.buttons["Undo"])
        see(text("Today"))

        swipeToDelete(text("Today"))
        seeGone(text("Today"))
    }

    private func openAndCloseTheWeightHistory() {
        seeGone(app.buttons["Show more"])
        tap(button(startingWith: "History"))
        see(app.buttons["Show more"])
        tap(button(startingWith: "History"))
        seeGone(app.buttons["Show more"])
    }

    private func goBack() {
        tap(app.navigationBars.buttons["BackButton"])
    }

    private func bringAboveTheTabBar(_ row: XCUIElement) {
        waitUntil("The row stands above the tab bar") {
            if row.isHittable { return true }
            self.app.swipeUp()
            return false
        }
    }

    private func swipeToDelete(_ row: XCUIElement) {
        bringAboveTheTabBar(row)
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -120, dy: 0)))
        tap(app.buttons["Delete"])
    }
}
