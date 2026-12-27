import XCTest
@testable import Caloriest

@MainActor
final class NumericSanitizerTests: BaseTestCase {

    func test_sanitize_aComma_becomesThePoint() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("12,3", precision: 1),
            "12.3",
            "A comma is the decimal separator too, so the fraction is not lost."
        )
    }

    func test_sanitize_withoutDecimals_dropsTheFraction() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("2.5", precision: 0),
            "2",
            "A field for whole numbers drops the point and everything after it."
        )
    }

    func test_sanitize_aSecondPoint_isDropped() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("1.2.3", precision: 2),
            "1.23",
            "Only the first point is the separator; the digits after a second one stay in the fraction."
        )
    }

    func test_sanitize_pastedText_keepsOnlyTheNumber() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("ab220.0c", precision: 1),
            "220.0",
            "Letters around a pasted number are dropped."
        )
    }

    func test_sanitize_aPointTypedFirst_isKept() {
        XCTAssertEqual(
            NumericSanitizer.sanitize(".5", precision: 1),
            ".5",
            "A number may begin with the point: '.5' must not become '5'."
        )
    }

    func test_sanitize_zerosInFrontOfTheNumber_areDropped() {
        XCTAssertEqual(NumericSanitizer.sanitize("015000", precision: 0), "15000")
        XCTAssertEqual(NumericSanitizer.sanitize("0250", precision: 1), "250")
        XCTAssertEqual(NumericSanitizer.sanitize("072.5", precision: 1), "72.5")
    }

    func test_sanitize_aLoneZeroStays() {
        XCTAssertEqual(NumericSanitizer.sanitize("0", precision: 1), "0")
        XCTAssertEqual(NumericSanitizer.sanitize("00", precision: 1), "0")
        XCTAssertEqual(NumericSanitizer.sanitize("0.5", precision: 1), "0.5")
    }
}
