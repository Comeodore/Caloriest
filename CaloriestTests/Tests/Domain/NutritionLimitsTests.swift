import XCTest
@testable import Caloriest

@MainActor
final class NutritionLimitsTests: BaseTestCase {

    func test_portionGrams_allowsWhatTheAppItselfLogs() {
        XCTAssertEqual(NutritionLimits.portionGrams, 99_999, accuracy: 0.0001)
        XCTAssertGreaterThan(NutritionLimits.portionTypedDigits, String(Int(NutritionLimits.portionGrams)).count)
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
}
