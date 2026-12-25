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
}
