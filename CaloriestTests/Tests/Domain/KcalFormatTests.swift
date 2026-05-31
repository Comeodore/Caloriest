import XCTest
@testable import Caloriest

@MainActor
final class KcalFormatTests: BaseTestCase {

    func test_plain_int_1234_hasNoThousandsSeparator() {
        XCTAssertEqual(KcalFormat.plain(1234), "1234")
    }

    func test_plain_int_zero_isZeroString() {
        XCTAssertEqual(KcalFormat.plain(0), "0")
    }

    func test_plain_int_oneMillion_hasNoGroupingMarks() {
        XCTAssertEqual(KcalFormat.plain(1_000_000), "1000000")
    }

    func test_plain_int_negative_keepsMinusOnly() {
        XCTAssertEqual(KcalFormat.plain(-50), "-50")
    }

    func test_rounded_half_matchesFoundationToNearestOrAwayFromZero() {
        XCTAssertEqual(KcalFormat.rounded(1234.5), 1235)
        XCTAssertEqual(KcalFormat.rounded(1234.4), 1234)
        XCTAssertEqual(KcalFormat.rounded(1234.6), 1235)
    }

    func test_rounded_exactInteger_isUnchanged() {
        XCTAssertEqual(KcalFormat.rounded(2000.0), 2000)
    }

    func test_plain_double_1233point7_roundsThenFormatsWithoutSeparator() {
        XCTAssertEqual(KcalFormat.plain(1233.7), "1234")
    }

    func test_plain_double_underOneThousand_isPlainDigits() {
        XCTAssertEqual(KcalFormat.plain(842.0), "842")
    }

    func test_grams_2point4_roundsDown() {
        XCTAssertEqual(MacroFormat.grams(2.4), 2)
    }

    func test_grams_2point6_roundsUp() {
        XCTAssertEqual(MacroFormat.grams(2.6), 3)
    }

    func test_grams_nil_isZero() {
        XCTAssertEqual(MacroFormat.grams(nil), 0)
    }

    func test_grams_optionalValue_roundsLikeNonOptional() {
        XCTAssertEqual(MacroFormat.grams(Double?.some(149.5)), 150)
    }
}
