import XCTest
@testable import Caloriest

@MainActor
final class MacroGramsTests: BaseTestCase {

    func test_from_2000kcal_defaultSplit_matchesWorkedExampleInSkill() {
        let grams = MacroGrams.from(dailyKcal: 2000, split: .default)
        XCTAssertEqual(grams.protein, 150.0, accuracy: 0.01)
        XCTAssertEqual(grams.fat, 66.67, accuracy: 0.01)
        XCTAssertEqual(grams.carbs, 200.0, accuracy: 0.01)
    }

    func test_from_zeroKcal_returnsAllZeros() {
        let grams = MacroGrams.from(dailyKcal: 0, split: .default)
        XCTAssertEqual(grams.protein, 0.0, accuracy: 0.001)
        XCTAssertEqual(grams.fat, 0.0, accuracy: 0.001)
        XCTAssertEqual(grams.carbs, 0.0, accuracy: 0.001)
    }
}
