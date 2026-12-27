import XCTest
@testable import Caloriest

@MainActor
final class MacroGramsTests: BaseTestCase {

    func test_from_2000kcal_defaultSplit_is150gProtein_67gFat_200gCarbs() {
        let grams = MacroGrams.from(dailyKcal: 2000, split: .default)
        XCTAssertEqual(grams.protein, 150.0, accuracy: 0.01)
        XCTAssertEqual(grams.fat, 66.67, accuracy: 0.01)
        XCTAssertEqual(grams.carbs, 200.0, accuracy: 0.01)
    }
}
