@testable import Caloriest
import XCTest

@MainActor
final class MacroGramsTests: BaseTestCase {

    func test_from_2000kcal_defaultSplit_protein_is150g_matchesAtwaterFactor4() {
        let grams = MacroGrams.from(dailyKcal: 2000, split: .default)
        XCTAssertEqual(grams.protein, 150.0, accuracy: 0.01)
    }

    func test_from_2000kcal_defaultSplit_fat_is66_67g_matchesAtwaterFactor9() {
        let grams = MacroGrams.from(dailyKcal: 2000, split: .default)
        XCTAssertEqual(grams.fat, 2000.0 * 0.30 / 9.0, accuracy: 0.01)
    }

    func test_from_2000kcal_defaultSplit_carbs_is200g_matchesAtwaterFactor4() {
        let grams = MacroGrams.from(dailyKcal: 2000, split: .default)
        XCTAssertEqual(grams.carbs, 200.0, accuracy: 0.01)
    }

    func test_from_proteinDividedByFour_matchesAtwaterFactor() {
        let split = MacroSplit(protein: 0.30, fat: 0.30, carbs: 0.40)
        let grams = MacroGrams.from(dailyKcal: 1800, split: split)
        XCTAssertEqual(grams.protein, 1800.0 * 0.30 / 4.0, accuracy: 0.01)
    }

    func test_from_fatDividedByNine_matchesAtwaterFactor() {
        let split = MacroSplit(protein: 0.30, fat: 0.30, carbs: 0.40)
        let grams = MacroGrams.from(dailyKcal: 1800, split: split)
        XCTAssertEqual(grams.fat, 1800.0 * 0.30 / 9.0, accuracy: 0.01)
    }

    func test_from_carbsDividedByFour_matchesAtwaterFactor() {
        let split = MacroSplit(protein: 0.30, fat: 0.30, carbs: 0.40)
        let grams = MacroGrams.from(dailyKcal: 1800, split: split)
        XCTAssertEqual(grams.carbs, 1800.0 * 0.40 / 4.0, accuracy: 0.01)
    }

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
