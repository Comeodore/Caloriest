import XCTest
@testable import Caloriest

final class QuantityTests: BaseTestCase {

    func test_amountKeepsOneDecimalAndSaysTheUnit() {
        let separator = Locale.current.decimalSeparator ?? "."
        XCTAssertEqual(Quantity.amount(12.54, isLiquid: false), "12\(separator)5 g")
        XCTAssertEqual(Quantity.amount(200, isLiquid: true), "200 ml")
        XCTAssertEqual(Quantity.amount(80, isLiquid: nil), "80 g")
    }

    func test_largeNumbersAreGrouped_smallOnesKeepOneDecimal() {
        let group = Locale.current.groupingSeparator ?? ""
        let separator = Locale.current.decimalSeparator ?? "."
        XCTAssertEqual(Quantity.number(1234.56), "1\(group)234\(separator)6")
        XCTAssertEqual(Quantity.number(1100), "1\(group)100")
        XCTAssertEqual(Quantity.number(100.05), "100\(separator)1")
        XCTAssertEqual(Quantity.number(.nan), "—")
    }

    func test_caloriesAreWholeAndGrouped() {
        let group = Locale.current.groupingSeparator ?? ""
        XCTAssertEqual(Quantity.kcal(2379.6), "2\(group)380 kcal")
        XCTAssertEqual(Quantity.kcalPer100(141.5, isLiquid: true), "142 kcal / 100 ml")
        XCTAssertEqual(Quantity.kcalPer100(141.4, isLiquid: nil), "141 kcal / 100 g")
    }

    func test_kilogramsKeepOneDecimal() {
        let separator = Locale.current.decimalSeparator ?? "."
        XCTAssertEqual(Quantity.kilograms(71.45), "71\(separator)5 kg")
    }
}
