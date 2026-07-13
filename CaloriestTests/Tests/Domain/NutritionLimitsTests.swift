import XCTest
@testable import Caloriest

@MainActor
final class NutritionLimitsTests: BaseTestCase {

    func test_portionGrams_matches999_perCLAUDEmdCapsTable() {
        XCTAssertEqual(
            NutritionLimits.portionGrams,
            999,
            accuracy: 0.0001,
            "CLAUDE.md Numeric input caps table: 'portion g ≤999'. Catches: a digit typo (e.g. 9999) or the " +
                "constant swapped with a different field's cap."
        )
    }

    func test_customKcal_matches9999point9_asDecimalInclusiveFieldCap() {
        XCTAssertEqual(
            NutritionLimits.customKcal,
            9999.9,
            accuracy: 0.0001,
            "CLAUDE.md caps table digit cap 'custom kcal ≤9999' expressed as the decimal-inclusive precision-1 " +
                "field cap (9999.9), per the one-decimal NumericTextField entry rule. Catches: truncating to the " +
                "bare integer 9999.0, or a digit typo (e.g. 999.9)."
        )
    }

    func test_dailyTargetKcal_matches9999_asWholeNumberCap() {
        XCTAssertEqual(
            NutritionLimits.dailyTargetKcal,
            9999,
            "CLAUDE.md Numeric input caps: no decimal-inclusive variant exists for the daily target — it is an " +
                "Int digit cap, unlike customKcal/customMacroGrams. Catches: swapping in the wrong sibling constant " +
                "or a digit typo (e.g. 99999)."
        )
    }

    func test_customMacroGrams_matches999point9_asDecimalInclusiveFieldCap() {
        XCTAssertEqual(
            NutritionLimits.customMacroGrams,
            999.9,
            accuracy: 0.0001,
            "CLAUDE.md caps table digit cap 'custom macro ≤999' expressed as the decimal-inclusive precision-1 " +
                "field cap (999.9). Catches: truncating to the bare integer 999.0, or being swapped with " +
                "portionGrams (also 999-rooted but NOT decimal-inclusive)."
        )
    }

    func test_customKcal_andCustomMacroGrams_areBothStrictlyGreaterThanTheirWholeNumberCounterparts() {
        XCTAssertGreaterThan(
            NutritionLimits.customKcal,
            9999,
            "The decimal-inclusive field caps must exceed their CLAUDE.md digit-cap counterparts by design " +
                "(they admit one more tenth of a unit before rejecting input). Catches: the .9 suffix being " +
                "dropped from either constant, collapsing the deliberate integer-vs-decimal-cap distinction."
        )
        XCTAssertGreaterThan(
            NutritionLimits.customMacroGrams,
            999,
            "Same invariant for customMacroGrams vs the CLAUDE.md 'custom macro ≤999' digit cap."
        )
    }
}
