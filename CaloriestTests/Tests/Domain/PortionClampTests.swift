import XCTest
@testable import Caloriest

@MainActor
final class PortionClampTests: BaseTestCase {

    func test_portionStatic_minGramsIs1_perCLAUDEmdCapsTable() {
        XCTAssertEqual(
            PortionClamp.portion.minGrams,
            1,
            "CLAUDE.md Numeric input caps: 'portion g ≤99999' implies a floor of 1 (grams can't be zero/negative). " +
                "Catches: a wrong floor constant (e.g. 0) shipped on the static preset."
        )
    }

    func test_portionStatic_capEqualsNutritionLimitsPortionGrams() {
        XCTAssertEqual(
            PortionClamp.portion.cap,
            NutritionLimits.portionGrams,
            "PortionClamp.portion must be wired to NutritionLimits.portionGrams (single source of truth for the " +
                "99999 cap), not a duplicated literal. Catches: the static preset silently drifting from the shared " +
                "constant, or being wired to the wrong constant (e.g. customMacroGrams)."
        )
    }

    func test_clamp_belowMin_0point5_raisesTo1() {
        XCTAssertEqual(
            PortionClamp.portion.clamp(0.5),
            1,
            accuracy: 0.0001,
            "Spec: clamp = min(max(minGrams, v), cap); v=0.5 < minGrams=1 → max raises it to 1, min(1,99999) keeps it. " +
                "Catches: swapped min/max (would instead push 0.5 toward the cap, e.g. min(0.5,99999)=0.5 unclamped)."
        )
    }

    func test_clamp_atExactCap_999_staysAt99999() {
        XCTAssertEqual(
            PortionClamp.portion.clamp(99999),
            99999,
            accuracy: 0.0001,
            "Spec boundary: v == cap must pass through unchanged. Catches: an off-by-one cap (e.g. cap-1) that " +
                "would clamp the exact boundary value down."
        )
    }

    func test_clamp_above100000_isCappedTo99999() {
        XCTAssertEqual(
            PortionClamp.portion.clamp(100_000),
            99999,
            accuracy: 0.0001,
            "Spec boundary: v=100000 > cap=99999 must be capped down to 99999. Catches: an inverted min/max nesting " +
                "that would let 100000 pass through uncapped, or a cap set to 100000."
        )
    }

    func test_clamp_atExactMin_1_staysAt1() {
        XCTAssertEqual(
            PortionClamp.portion.clamp(1),
            1,
            accuracy: 0.0001,
            "Spec boundary: v == minGrams must pass through unchanged. Catches: a strict '<' floor comparison " +
                "that would still bump the exact minimum."
        )
    }

    func test_clamp_negativeValue_raisesToMin() {
        XCTAssertEqual(
            PortionClamp.portion.clamp(-5),
            1,
            accuracy: 0.0001,
            "Defensive boundary: a negative grams value must never survive the clamp. Catches: a sign-flipped " +
                "comparison (e.g. min instead of max on the floor side) that would let negative values through."
        )
    }

    func test_clamp_midRangeValue_passesThroughUnchanged() {
        XCTAssertEqual(
            PortionClamp.portion.clamp(150),
            150,
            accuracy: 0.0001,
            "Spec: values strictly between minGrams and cap are untouched. Catches: a broken clamp that always " +
                "snaps to a boundary (e.g. always returning cap or always returning minGrams)."
        )
    }

    func test_clamp_customInstance_generalFormulaHoldsForArbitraryBounds() {
        let clamp = PortionClamp(minGrams: 10, cap: 200)
        XCTAssertEqual(
            clamp.clamp(5),
            10,
            accuracy: 0.0001,
            "General clamp formula must work for any (minGrams, cap) pair, not just the shared .portion preset. " +
                "5 < minGrams=10 → raised to 10. Catches: minGrams/cap hardcoded to the .portion preset's numbers."
        )
        XCTAssertEqual(
            clamp.clamp(250),
            200,
            accuracy: 0.0001,
            "250 > cap=200 → capped to 200 for a custom instance. Catches: cap hardcoded to 99999 instead of the " +
                "instance's own stored cap."
        )
        XCTAssertEqual(
            clamp.clamp(100),
            100,
            accuracy: 0.0001,
            "100 is within [10, 200] → passes through unchanged for a custom instance."
        )
    }

    func test_willSoftCap_atExactCap_999_isFalse() {
        XCTAssertFalse(
            PortionClamp.portion.willSoftCap(99999),
            "Spec: willSoftCap(99999) = false — the boundary value itself does not trigger the soft-cap warning. " +
                "Catches: '>=' used instead of '>' in the willSoftCap comparison."
        )
    }

    func test_willSoftCap_justAboveCap_99999point0001_isTrue() {
        XCTAssertTrue(
            PortionClamp.portion.willSoftCap(99_999.0001),
            "Spec: willSoftCap(99_999.0001) = true — any value strictly above the cap trips the soft-cap warning. " +
                "Catches: '>' accidentally written as '>=' with a rounded/truncated comparison that misses this delta."
        )
    }

    func test_willSoftCap_wellBelowCap_500_isFalse() {
        XCTAssertFalse(
            PortionClamp.portion.willSoftCap(500),
            "A value well inside the range must never soft-cap. Catches: an inverted comparison direction " +
                "('<' instead of '>') that would flag every below-cap value as soft-capped."
        )
    }

    func test_willSoftCap_wellAboveCap_100000_isTrue() {
        XCTAssertTrue(
            PortionClamp.portion.willSoftCap(100_000),
            "A value well past the cap must always soft-cap. Catches: an inverted comparison direction that " +
                "would never flag any value."
        )
    }

    func test_sameGrams_bothNil_isTrue() {
        XCTAssertTrue(
            PortionClamp.sameGrams(nil, nil),
            "Portion feature spec: sameGrams(nil, nil) must be true — no stored portion on either side is " +
                "'unchanged', not a mismatch. Catches: a guard that returns false whenever either side is nil, " +
                "which would make every food-with-no-serving look 'portion changed' on every commit."
        )
    }

    func test_sameGrams_lhsNilRhsValue_isFalse() {
        XCTAssertFalse(
            PortionClamp.sameGrams(nil, 150),
            "Portion feature spec: sameGrams(nil, 150) must be false — a missing value is never equal to a " +
                "concrete grams value. Catches: nil being coerced to 0 or to the other side's value before compare."
        )
    }

    func test_sameGrams_lhsValueRhsNil_isFalse() {
        XCTAssertFalse(
            PortionClamp.sameGrams(150, nil),
            "Symmetric to the nil/value case with sides swapped. Catches: an implementation that only null-checks " +
                "one parameter (e.g. 'guard let rhs else { return true }'), which would wrongly pass this direction."
        )
    }

    func test_sameGrams_150point0_vs_150point04_atDisplayPrecision_isTrue() {
        XCTAssertTrue(
            PortionClamp.sameGrams(150.0, 150.04),
            "Portion feature spec: sameGrams compares at display precision (MacroFormat.oneDecimal), which rounds " +
                "and strips trailing zeros — 150.0 → \"150\", 150.04 → \"150\" (rounds to the tenth: 150.04*10=1500.4 " +
                "rounds to 1500 → 150.0 → \"150\"). Catches: an exact Double '==' compare, which would treat these " +
                "as different and report a spurious portion change on every food-repository write."
        )
    }

    func test_sameGrams_150_vs_151_isFalse() {
        XCTAssertFalse(
            PortionClamp.sameGrams(150, 151),
            "Portion feature spec: sameGrams(150, 151) must be false — a whole-gram difference survives display " +
                "rounding (\"150\" vs \"151\"). Catches: a comparison tolerance loose enough to round to the nearest " +
                "10 (or otherwise coarser than one decimal place), which would wrongly call this pair equal."
        )
    }
}
