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
}
