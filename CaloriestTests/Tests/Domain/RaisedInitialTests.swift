@testable import Caloriest
import XCTest

final class RaisedInitialTests: XCTestCase {

    func test_onlyTheFirstLetter_isRaised() {
        XCTAssertEqual("сир кисломолочний".raisedInitial, "Сир кисломолочний")
        XCTAssertEqual("iPhone".raisedInitial, "IPhone")
    }
}
