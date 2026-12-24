import XCTest
@testable import Caloriest

@MainActor
final class MealTests: BaseTestCase {

    func test_mealsAreCalledByTheirPlainNames() {
        XCTAssertEqual(Meal.allCases.map(\.displayName), ["Breakfast", "Lunch", "Dinner", "Snacks"])
    }

    func test_storedValuesOfMealsStayTheSame() {
        XCTAssertEqual(Meal.allCases.map(\.rawValue), ["breakfast", "lunch", "dinner", "snacks"])
    }

    func test_everyPhraseNamesItsOwnMeal() {
        for meal in Meal.allCases {
            for phrase in [meal.addTitle, meal.addedMessage, meal.recentTitle] {
                XCTAssertTrue(phrase.hasSuffix(meal.displayName), "\(phrase) must name \(meal.displayName)")
            }
        }
    }
}
