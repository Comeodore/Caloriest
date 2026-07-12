import XCTest
@testable import Caloriest

@MainActor
final class MealTests: BaseTestCase {

    func test_meal_other_displayName_isSnacksOther() {
        XCTAssertEqual(
            Meal.other.displayName,
            "Snacks/Other",
            "CLAUDE.md §2 (June 2026 change): Meal.other displayName changed from 'Snacks' to 'Snacks/Other'. " +
                "Catches a regression where the display string reverts to the old value."
        )
    }

    func test_meal_other_rawValue_isOther_notSnacks_perSchema6() {
        XCTAssertEqual(
            Meal.other.rawValue,
            "other",
            "CLAUDE.md §6: 'The fourth meal slot is named \"other\", not \"snacks\"'. " +
                "rawValue is the wire-format value stored in Firestore — must never change without a migration. " +
                "Catches a regression where the displayName rename accidentally changes the rawValue."
        )
    }

    func test_meal_breakfast_displayName_isBreakfast() {
        XCTAssertEqual(
            Meal.breakfast.displayName,
            "Breakfast",
            "Meal.breakfast displayName must be 'Breakfast' — catches a case-fold or rename regression"
        )
    }

    func test_meal_lunch_displayName_isLunch() {
        XCTAssertEqual(
            Meal.lunch.displayName,
            "Lunch",
            "Meal.lunch displayName must be 'Lunch'"
        )
    }

    func test_meal_dinner_displayName_isDinner() {
        XCTAssertEqual(
            Meal.dinner.displayName,
            "Dinner",
            "Meal.dinner displayName must be 'Dinner'"
        )
    }

    func test_meal_other_rawValue_doesNotMatchDisplayName() {
        XCTAssertNotEqual(
            Meal.other.rawValue,
            Meal.other.displayName,
            "CLAUDE.md §6: rawValue ('other') and displayName ('Snacks/Other') are intentionally distinct. " +
                "Catches a copy-paste where displayName is accidentally set to rawValue."
        )
    }
}
