import XCTest
@testable import Caloriest

@MainActor
final class KcalFormatTests: BaseTestCase {

    func test_oneDecimal_aWholeNumber_hasNoDecimal() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(100.0),
            "100",
            "A trailing .0 is stripped — 100.0 → '100'. Catches: returning '100.0' when the integer check is omitted."
        )
    }

    func test_oneDecimal_aHalf_isKept() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(100.5),
            "100.5",
            "100.5 has a meaningful tenth → '100.5'. Catches: truncating to '100' (dropping the decimal half-gram)."
        )
    }

    func test_oneDecimal_roundsToTheNearestTenth_halvesUp() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(100.05),
            "100.1",
            "100.05 rounds to 100.1 at the tenth → '100.1'. Catches: floor-rounding that would keep '100.0' → " +
                "stripped to '100'."
        )
    }
}
