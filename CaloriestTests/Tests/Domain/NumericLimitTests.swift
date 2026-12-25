import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class NumericLimitTests: BaseTestCase {

    func test_everyFieldTakesAsManyDigitsAsItsLargestValue() {
        XCTAssertEqual(NumericLimit.weight.intDigits, 3)
        XCTAssertEqual(NumericLimit.height.intDigits, 3)
        XCTAssertEqual(NumericLimit.dailyKcal.intDigits, 4)
        XCTAssertEqual(NumericLimit.productKcal.intDigits, 4)
        XCTAssertEqual(NumericLimit.macroGrams.intDigits, 3)
        XCTAssertEqual(NumericLimit.amount(isLiquid: false).intDigits, 4)
        XCTAssertEqual(NumericLimit.ingredient(isLiquid: false).intDigits, 4)
        XCTAssertEqual(NumericLimit.cookedWeight(isLiquid: false).intDigits, 5)
        XCTAssertEqual(NumericLimit.reminderCount.intDigits, 2)
    }

    func test_widestText_hasTheDecimalsOfTheField() {
        XCTAssertEqual(NumericLimit.weight.widestText, "888.8")
        XCTAssertEqual(NumericLimit.dailyKcal.widestText, "8888")
    }

    func test_message_saysWhatIsAllowed() {
        XCTAssertEqual(NumericLimit.weight.message, "Enter 30\u{2013}220\(nbsp)kg")
        XCTAssertEqual(NumericLimit.height.message, "Enter 120\u{2013}220\(nbsp)cm")
        XCTAssertEqual(NumericLimit.ingredient(isLiquid: true).message, "Enter 1 to \(Quantity.amount(5000, isLiquid: true))")
        XCTAssertEqual(NumericLimit.amount(isLiquid: false).message, "Up to \(Quantity.amount(9999, isLiquid: false))")
        XCTAssertEqual(NumericLimit.amount(isLiquid: true).message, "Up to \(Quantity.amount(9999, isLiquid: true))")
        XCTAssertEqual(NumericLimit.dailyKcal.message, "Up to \(Quantity.kcal(9999))")
        XCTAssertEqual(NumericLimit.productKcal.message, "Up to \(Quantity.kcal(9999))")
        XCTAssertEqual(NumericLimit.macroGrams.message, "Up to \(Quantity.amount(999.9, isLiquid: false))")
        XCTAssertEqual(NumericLimit.cookedWeight(isLiquid: false).message, "Up to \(Quantity.amount(20000, isLiquid: false))")
    }

    func test_wholeDigits_ignoreLeadingZerosAndDecimals() {
        XCTAssertEqual(NumericSanitizer.wholeDigits(in: "0084,25"), 2)
        XCTAssertEqual(NumericSanitizer.wholeDigits(in: "1500"), 4)
        XCTAssertEqual(NumericSanitizer.wholeDigits(in: "0"), 0)
        XCTAssertEqual(NumericSanitizer.wholeDigits(in: ""), 0)
    }

    func test_sanitizeWithoutALimit_neverCutsWholeDigits() {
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
        XCTAssertFalse(typing("0", into: "150", limit: .weight))
        XCTAssertEqual(hint?.text, "Enter 30\u{2013}220\(nbsp)kg")
    }

    func test_aDigitThatFits_isTakenSilently() {
        XCTAssertTrue(typing("0", into: "15", limit: .weight))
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
