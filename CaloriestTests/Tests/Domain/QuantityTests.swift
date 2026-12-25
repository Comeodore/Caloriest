import XCTest
@testable import Caloriest

final class QuantityTests: BaseTestCase {

    func test_amountKeepsOneDecimalAndSaysTheUnit() {
        let separator = Locale.current.decimalSeparator ?? "."
        XCTAssertEqual(Quantity.amount(12.54, isLiquid: false), "12\(separator)5\(nbsp)g")
        XCTAssertEqual(Quantity.amount(200, isLiquid: true), "200\(nbsp)ml")
        XCTAssertEqual(Quantity.amount(80, isLiquid: nil), "80\(nbsp)g")
    }

    func test_largeNumbersAreGrouped_smallOnesKeepOneDecimal() {
        let group = Locale.current.groupingSeparator ?? ""
        let separator = Locale.current.decimalSeparator ?? "."
        XCTAssertEqual(Quantity.number(12345.56), "12\(group)345\(separator)6")
        XCTAssertEqual(Quantity.number(11000), "11\(group)000")
        XCTAssertEqual(Quantity.number(100.05), "100\(separator)1")
        XCTAssertEqual(Quantity.number(.nan), "—")
    }

    func test_caloriesAreWholeAndGrouped() {
        let group = Locale.current.groupingSeparator ?? ""
        XCTAssertEqual(Quantity.kcal(12379.6), "12\(group)380\(nbsp)kcal")
        XCTAssertEqual(Quantity.kcalPer100(141.5, isLiquid: true), "142\(nbsp)kcal / 100\(nbsp)ml")
        XCTAssertEqual(Quantity.kcalPer100(141.4, isLiquid: nil), "141\(nbsp)kcal / 100\(nbsp)g")
    }

    func test_kilogramsKeepOneDecimal() {
        let separator = Locale.current.decimalSeparator ?? "."
        XCTAssertEqual(Quantity.kilograms(71.45), "71\(separator)5\(nbsp)kg")
    }

    func test_tenths_alwaysShowOneDecimal_andNoUnit() {
        let separator = Locale.current.decimalSeparator ?? "."
        XCTAssertEqual(Quantity.tenths(87), "87\(separator)0")
        XCTAssertEqual(Quantity.tenths(84.2), "84\(separator)2")
        XCTAssertEqual(Quantity.tenths(120), "120\(separator)0")
    }

    func test_tenths_roundToTheNearestTenth_halvesUp() {
        let separator = Locale.current.decimalSeparator ?? "."
        XCTAssertEqual(Quantity.tenths(84.24), "84\(separator)2")
        XCTAssertEqual(Quantity.tenths(84.25), "84\(separator)3")
        XCTAssertEqual(Quantity.tenths(84.35), "84\(separator)4")
        XCTAssertEqual(Quantity.tenths(86.96), "87\(separator)0")
    }

    func test_tenths_ofNoNumber_isADash() {
        XCTAssertEqual(Quantity.tenths(.nan), "—")
    }

    func test_aNumberAndItsUnit_areNeverPartedByAnOrdinarySpace() {
        let texts: [(text: String, unit: String)] = [
            (Quantity.amount(150, isLiquid: false), "g"),
            (Quantity.amount(150, isLiquid: nil), "g"),
            (Quantity.amount(150, isLiquid: true), "ml"),
            (Quantity.wholeGrams(150.4), "g"),
            (Quantity.kilograms(71.5), "kg"),
            (Quantity.kcal(206), "kcal"),
            (Quantity.kcal(205.6), "kcal")
        ]
        for (text, unit) in texts {
            XCTAssertFalse(text.contains(" "), text)
            XCTAssertTrue(text.hasSuffix("\(nbsp)\(unit)"), text)
        }
        XCTAssertEqual(Quantity.kcalPer100(206, isLiquid: false), "206\(nbsp)kcal / 100\(nbsp)g")
        XCTAssertEqual(Quantity.kcalPer100(206, isLiquid: true), "206\(nbsp)kcal / 100\(nbsp)ml")
    }
}
