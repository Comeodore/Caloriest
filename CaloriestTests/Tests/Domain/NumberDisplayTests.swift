import XCTest
@testable import Caloriest

@MainActor
final class NumberDisplayTests: BaseTestCase {

    func test_anyNumber_canBeShown() {
        for value in [1e300, -1e300, Double.infinity, -Double.infinity, Double.nan, Double.greatestFiniteMagnitude] {
            _ = KcalFormat.rounded(value)
            _ = KcalFormat.plain(value)
            _ = MacroFormat.grams(value)
            _ = MacroFormat.oneDecimal(value)
            _ = MacroFormat.decimal(value, precision: 0)
        }
    }

    func test_ordinaryNumbers_areUnchanged() {
        XCTAssertEqual(KcalFormat.rounded(412.5), 413)
        XCTAssertEqual(KcalFormat.rounded(-0.4), 0)
        XCTAssertEqual(MacroFormat.grams(99_999), 99_999)
        XCTAssertEqual(MacroFormat.oneDecimal(3.44), "3.4")
        XCTAssertEqual(MacroFormat.oneDecimal(12), "12")
    }
}
