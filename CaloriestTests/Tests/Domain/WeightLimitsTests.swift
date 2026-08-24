import XCTest
@testable import Caloriest

@MainActor
final class WeightLimitsTests: BaseTestCase {

    func test_clamp_belowMin_29_9_clampsUpTo30_expectedFromSpec() {
        XCTAssertEqual(
            WeightLimits.clamp(29.9), 30,
            "Spec (docs/features/weight.md Logging): valid range is 30-220 kg. 29.9 sits just below the " +
                "floor and must clamp up to exactly 30. Catches: an off-by-one floor (29 instead of 30) or a " +
                "missing lower clamp that would let 29.9 pass through unchanged."
        )
    }

    func test_clamp_atMin30_isUnchanged_boundary_expectedFromSpec() {
        XCTAssertEqual(
            WeightLimits.clamp(30), 30,
            "30 is the inclusive floor and must pass through unchanged. Catches: a strict '>' comparison that " +
                "would spuriously clamp the boundary value itself."
        )
    }

    func test_clamp_atMax220_isUnchanged_boundary_expectedFromSpec() {
        XCTAssertEqual(
            WeightLimits.clamp(220), 220,
            "220 is the inclusive ceiling and must pass through unchanged. Catches: a strict '<' comparison " +
                "that would spuriously clamp the boundary value itself."
        )
    }

    func test_clamp_above220_1_clampsDownTo220_expectedFromSpec() {
        XCTAssertEqual(
            WeightLimits.clamp(220.1), 220,
            "220.1 sits just above the ceiling and must clamp down to exactly 220. Catches: an off-by-one " +
                "ceiling (221 instead of 220) or a missing upper clamp."
        )
    }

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

    func test_maxIntDigits_is3_expectedFromSpec() {
        XCTAssertEqual(
            WeightLimits.maxIntDigits, 3,
            "Spec (handoff): the weight field caps at 3 integer digits (up to 220, never 4 digits). Catches: " +
                "a drifted cap that would let a 4-digit integer part through the numeric focus engine."
        )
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
