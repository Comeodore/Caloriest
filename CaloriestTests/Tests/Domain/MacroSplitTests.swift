import XCTest
@testable import Caloriest

@MainActor
final class MacroSplitTests: BaseTestCase {

    func test_defaultSplit_protein_is0_30() {
        XCTAssertEqual(MacroSplit.default.protein, 0.30, accuracy: 0.0001)
    }

    func test_defaultSplit_fat_is0_30() {
        XCTAssertEqual(MacroSplit.default.fat, 0.30, accuracy: 0.0001)
    }

    func test_defaultSplit_carbs_is0_40() {
        XCTAssertEqual(MacroSplit.default.carbs, 0.40, accuracy: 0.0001)
    }

    func test_defaultSplit_sumsTo1_0() {
        let sum = MacroSplit.default.protein + MacroSplit.default.fat + MacroSplit.default.carbs
        XCTAssertEqual(sum, 1.0, accuracy: 1e-6)
    }

    func test_defaultSplit_isValid() {
        XCTAssertTrue(MacroSplit.default.isValid)
    }

    func test_isValid_returnsFalse_whenSumExceeds1() {
        let invalid = MacroSplit(protein: 0.40, fat: 0.40, carbs: 0.40)
        XCTAssertFalse(invalid.isValid)
    }

    func test_isValid_returnsFalse_whenSumBelow1() {
        let invalid = MacroSplit(protein: 0.20, fat: 0.20, carbs: 0.20)
        XCTAssertFalse(invalid.isValid)
    }

    func test_isValid_returnsFalse_whenNegativeComponent() {
        let invalid = MacroSplit(protein: -0.10, fat: 0.60, carbs: 0.50)
        XCTAssertFalse(invalid.isValid)
    }

    func test_isValid_returnsTrue_forCustomSplitSummingTo1() {
        let custom = MacroSplit(protein: 0.25, fat: 0.35, carbs: 0.40)
        let sum = custom.protein + custom.fat + custom.carbs
        XCTAssertEqual(sum, 1.0, accuracy: 1e-6)
        XCTAssertTrue(custom.isValid)
    }

    func test_isValid_tolerates_floatRoundingNearBoundary() {
        let p = 1.0 / 3.0
        let f = 1.0 / 3.0
        let c = 1.0 - p - f
        let split = MacroSplit(protein: p, fat: f, carbs: c)
        XCTAssertTrue(split.isValid)
    }
}
