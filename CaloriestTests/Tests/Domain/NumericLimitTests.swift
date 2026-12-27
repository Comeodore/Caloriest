import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class NumericLimitTests: BaseTestCase {

    func test_wholeDigits_ignoreLeadingZerosAndDecimals() {
        XCTAssertEqual(NumericSanitizer.wholeDigits(in: "0084,25"), 2)
        XCTAssertEqual(NumericSanitizer.wholeDigits(in: "1500"), 4)
        XCTAssertEqual(NumericSanitizer.wholeDigits(in: "0"), 0)
        XCTAssertEqual(NumericSanitizer.wholeDigits(in: ""), 0)
    }

    func test_sanitize_neverCutsWholeDigits() {
        XCTAssertEqual(NumericSanitizer.sanitize("150000", precision: 1), "150000")
        XCTAssertEqual(NumericSanitizer.sanitize("12,345", precision: 1), "12.3")
    }
}

@MainActor
final class NumericFieldLimitTests: BaseTestCase {

    private var hint: FormHint?

    private func typing(_ character: String, into text: String, limit: NumericLimit) -> Bool {
        let field = UITextField()
        field.text = text
        let coordinator = NumericTextField(
            text: .constant(text), limit: limit, font: .systemFont(ofSize: 12), textColor: .label, tintColor: .tintColor
        ) { _ in }.makeCoordinator()
        coordinator.hint = Binding(get: { self.hint }, set: { self.hint = $0 })
        return coordinator.textField(
            field, shouldChangeCharactersIn: NSRange(location: text.count, length: 0), replacementString: character
        )
    }

    func test_oneDigitTooMany_isNotTaken_andTheReasonIsTold() {
        XCTAssertFalse(typing("0", into: "1500", limit: .ingredient(isLiquid: false)))
        XCTAssertEqual(hint?.text, "Enter 1 to \(5000.formatted())\(nbsp)g")
    }

    func test_aDigitThatFits_isTakenSilently() {
        XCTAssertTrue(typing("0", into: "150", limit: .ingredient(isLiquid: false)))
        XCTAssertNil(hint)
    }

    func test_anOldNumberLongerThanTheLimit_canStillBeEdited() {
        let field = UITextField()
        field.text = "12000"
        let coordinator = NumericTextField(
            text: .constant("12000"), limit: .amount(isLiquid: false), font: .systemFont(ofSize: 12), textColor: .label, tintColor: .tintColor
        ) { _ in }.makeCoordinator()
        coordinator.hint = Binding(get: { self.hint }, set: { self.hint = $0 })
        XCTAssertTrue(coordinator.textField(
            field, shouldChangeCharactersIn: NSRange(location: 0, length: 1), replacementString: "3"
        ))
        XCTAssertNil(hint)
    }
}
