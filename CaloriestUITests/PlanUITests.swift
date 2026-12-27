import XCTest

final class PlanUITests: UIJourneyTestCase {

    func test_newGoal_movesTheTargetOnTheCaloriesTab() {
        openWithData()
        let before = targetOnTheDay()

        tap(app.tabBars.buttons["Profile"])
        tap(button(startingWith: "Goal, "))
        tap(button(startingWith: "Keep my weight"))
        tap(app.buttons["Save"])
        see(button(startingWith: "Goal, Keep my weight"))

        tap(app.tabBars.buttons["Calories"])
        waitUntil("The day shows another target than before") {
            self.targetOnTheDay() != before
        }
    }

    private func targetOnTheDay() -> String? {
        let eaten = text(startingWith: "Eaten ")
        see(eaten)
        return eaten.label.components(separatedBy: " of ").last
    }
}
