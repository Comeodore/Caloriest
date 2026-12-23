import XCTest
@testable import Caloriest

@MainActor
final class WeightLimitsTests: BaseTestCase {

    func test_isInRange_29_9_returnsFalse_expectedFromSpec() {
        XCTAssertFalse(
            WeightLimits.isInRange(29.9),
            "29.9 is below the 30 kg floor. Catches: a mutant that widens the lower bound or drops the check."
        )
    }

    func test_isInRange_30_returnsTrue_boundary_expectedFromSpec() {
        XCTAssertTrue(
            WeightLimits.isInRange(30),
            "30 is the inclusive floor. Catches: a strict '>' comparison that would exclude the boundary."
        )
    }

    func test_isInRange_220_returnsTrue_boundary_expectedFromSpec() {
        XCTAssertTrue(
            WeightLimits.isInRange(220),
            "220 is the inclusive ceiling. Catches: a strict '<' comparison that would exclude the boundary."
        )
    }

    func test_isInRange_220_1_returnsFalse_expectedFromSpec() {
        XCTAssertFalse(
            WeightLimits.isInRange(220.1),
            "220.1 is above the 220 kg ceiling. Catches: a mutant that widens the upper bound or drops the check."
        )
    }
}
