import XCTest

final class NewUserUITests: UIJourneyTestCase {

    private static let targetShownWhenThereIsNone = "Eaten 0 of 2 000"

    func test_newUser_walksTheOnboarding_andLandsOnTheDayWithTheTarget() {
        openFresh("new")

        answer("First, about you", with: "Male")
        answer("Height and weight")
        answer("How active are you?", with: "Moderately active")
        answer("What is your goal?", with: "Lose weight")
        answer("Your target weight")

        see(text("Your daily target"))
        tap(app.buttons["Start tracking"])

        let eaten = text(startingWith: "Eaten 0 of ")
        see(eaten)
        XCTAssertNotEqual(eaten.label.replacing("\u{00A0}", with: " "), Self.targetShownWhenThereIsNone)
    }

    private func answer(_ question: String, with choice: String? = nil) {
        see(text(question))
        if let choice { tap(button(startingWith: choice)) }
        tap(app.buttons["Continue"])
        seeGone(text(question))
    }
}
