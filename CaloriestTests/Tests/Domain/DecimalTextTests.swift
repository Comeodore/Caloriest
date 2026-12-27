@testable import Caloriest
import XCTest

final class DecimalTextTests: XCTestCase {

    private let ukrainian = Locale(identifier: "uk_UA")
    private let american = Locale(identifier: "en_US")

    func test_aStoredNumberIsShownWithTheSeparatorOfThePhone() {
        XCTAssertEqual(DecimalText.shown("72.5", locale: ukrainian), "72,5")
        XCTAssertEqual(DecimalText.shown("72.5", locale: american), "72.5")
    }

    func test_aTypedNumberIsReadWhateverSeparatorThePhoneUses() {
        XCTAssertEqual(DecimalText.canonical("72,5", locale: ukrainian), "72.5")
        XCTAssertEqual(DecimalText.canonical("72.5", locale: american), "72.5")
        XCTAssertEqual(Double(DecimalText.canonical("72,", locale: ukrainian)), 72)
    }
}
