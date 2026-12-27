import XCTest
@testable import Caloriest

@MainActor
final class PortionClampTests: BaseTestCase {

    func test_clamp_belowOneGram_isOneGram() {
        XCTAssertEqual(
            PortionClamp.portion.clamp(0.5),
            1,
            accuracy: 0.0001,
            "clamp = min(max(minGrams, v), cap); v=0.5 < minGrams=1 → max raises it to 1, min(1,99999) keeps it. " +
                "Catches: swapped min/max (would instead push 0.5 toward the cap, e.g. min(0.5,99999)=0.5 unclamped)."
        )
    }

    func test_clamp_aboveTheLargestAmount_is99999() {
        XCTAssertEqual(
            PortionClamp.portion.clamp(100_000),
            99999,
            accuracy: 0.0001,
            "v=100000 > cap=99999 must be capped down to 99999. Catches: an inverted min/max nesting that would let " +
                "100000 pass through uncapped, or a cap set to 100000."
        )
    }

    func test_sameGrams_aMissingAndAKnownAmount_differ() {
        XCTAssertFalse(
            PortionClamp.sameGrams(nil, 150),
            "sameGrams(nil, 150) must be false — a missing value is never equal to a concrete grams value. Catches: " +
                "nil being coerced to 0 or to the other side's value before compare."
        )
    }

    func test_sameGrams_amountsThatLookTheSame_areTheSame() {
        XCTAssertTrue(
            PortionClamp.sameGrams(150.0, 150.04),
            "sameGrams compares at display precision (MacroFormat.oneDecimal), which rounds and strips trailing " +
                "zeros — 150.0 → \"150\", 150.04 → \"150\" (rounds to the tenth: 150.04*10=1500.4 rounds to 1500 → " +
                "150.0 → \"150\"). Catches: an exact Double '==' compare, which would treat these as different and " +
                "report a spurious portion change on every food-repository write."
        )
    }

    func test_sameGrams_oneGramApart_differ() {
        XCTAssertFalse(
            PortionClamp.sameGrams(150, 151),
            "sameGrams(150, 151) must be false — a whole-gram difference survives display rounding (\"150\" vs " +
                "\"151\"). Catches: a comparison tolerance loose enough to round to the nearest 10 (or otherwise " +
                "coarser than one decimal place), which would wrongly call this pair equal."
        )
    }
}
