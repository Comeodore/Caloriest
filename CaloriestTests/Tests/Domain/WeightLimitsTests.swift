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

    func test_maxIntDigits_keepsOneDigitMoreThanTheLimit() {
        XCTAssertEqual(WeightLimits.maxIntDigits, 4, "1500 must stay 1500, so that the screen can refuse it")
    }

    func test_precision_is1_expectedFromSpec() {
        XCTAssertEqual(
            WeightLimits.precision, 1,
            "Spec: the weight field carries exactly one decimal place, matching MacroFormat.oneDecimal display. " +
                "Catches: a precision drift that would allow two decimal places."
        )
    }

    func test_rangeHint_mentionsMinAndMaxAsIntegers_expectedFromSpec() {
        XCTAssertEqual(
            WeightLimits.rangeHint, "Enter 30\u{2013}220 kg",
            "Spec: rangeHint composes the integer floor and ceiling with an en dash, e.g. for the out-of-range " +
                "hint under the weight field. Catches: the wrong constants substituted, a hyphen instead of an " +
                "en dash, or a stray decimal place leaking into the integer-formatted bounds."
        )
    }
}
