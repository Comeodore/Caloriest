@testable import Caloriest
import XCTest

final class RaisedInitialTests: XCTestCase {

    func test_cyrillicQuery_startsWithACapital() {
        XCTAssertEqual("мол".raisedInitial, "Мол")
    }

    func test_latinQuery_startsWithACapital() {
        XCTAssertEqual("oat milk".raisedInitial, "Oat milk")
    }

    func test_onlyTheFirstLetter_isRaised() {
        XCTAssertEqual("сир кисломолочний".raisedInitial, "Сир кисломолочний")
        XCTAssertEqual("iPhone".raisedInitial, "IPhone")
    }

    func test_capitalsTypedByTheUser_stay() {
        XCTAssertEqual("Мол".raisedInitial, "Мол")
        XCTAssertEqual("mOLOKO".raisedInitial, "MOLOKO")
    }

    func test_aNameThatStartsWithADigit_isUnchanged() {
        XCTAssertEqual("2,5% молоко".raisedInitial, "2,5% молоко")
    }

    func test_emptyText_staysEmpty() {
        XCTAssertEqual("".raisedInitial, "")
    }

    func test_letterWithUpturn_isRaised() {
        XCTAssertEqual("ґанок".raisedInitial, "Ґанок")
    }
}
