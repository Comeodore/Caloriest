@testable import Caloriest
import XCTest

final class UsualMealTests: XCTestCase {

    func test_usualMeal_followsTheHourOfTheDay() {
        let expected: [(hours: ClosedRange<Int>, meal: Meal)] = [
            (0...3, .snacks),
            (4...10, .breakfast),
            (11...15, .lunch),
            (16...16, .snacks),
            (17...21, .dinner),
            (22...23, .snacks)
        ]
        for (hours, meal) in expected {
            for hour in hours {
                XCTAssertEqual(Meal.usual(atHour: hour), meal, "hour \(hour)")
            }
        }
    }
}
