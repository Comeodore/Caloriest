import XCTest
@testable import Caloriest

@MainActor
final class BarcodeFormatTests: BaseTestCase {

    func test_gtin14_thirteenDigits_getOneLeadingZero() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("5449000030856"),
            "05449000030856",
            "A 13-digit EAN-13 gets exactly one leading zero, the form in which the server and the library keep it."
        )
    }

    func test_gtin14_fourteenDigits_stayTheSame() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("05449000030856"),
            "05449000030856",
            "A code that already has 14 digits gets no zero."
        )
    }

    func test_gtin14_aCodeWithLetters_staysTheSame() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("novus02850029000000"),
            "novus02850029000000",
            "Only digits are padded: a shop's own code with letters stays as it is."
        )
    }

    func test_gtin14_moreThanFourteenDigits_stayTheSame() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("123456789012345"),
            "123456789012345",
            "A code longer than 14 digits is neither padded nor cut."
        )
    }
}
