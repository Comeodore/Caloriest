import XCTest
@testable import Caloriest

@MainActor
final class IngredientIdentityTests: BaseTestCase {

    func test_matches_theSameBarcode_underDifferentNames() {
        let scanned = IngredientIdentity(barcode: "4820000000017", name: "Chicken thigh", brand: "BrandA")
        let history = IngredientIdentity(barcode: "4820000000017", name: "Куряче стегно", brand: nil)
        XCTAssertTrue(scanned.matches(history),
                      "Match by barcode when present — the same EAN identifies the same product regardless of " +
                          "name/brand spelling differences between sources.")
    }

    func test_doesNotMatch_differentBarcodes_withTheSameNameAndBrand() {
        let lhs = IngredientIdentity(barcode: "4820000000017", name: "Milk", brand: "Brand")
        let rhs = IngredientIdentity(barcode: "4820000000099", name: "Milk", brand: "Brand")
        XCTAssertFalse(lhs.matches(rhs),
                       "Dedupe key: barcode when present — when BOTH sides carry a barcode, the barcode comparison " +
                           "is authoritative; identical names must not override differing EANs.")
    }

    func test_matches_whenOneBarcodeIsMissing_byNameAndBrand_ignoringCaseAndSpaces() {
        let withBarcode = IngredientIdentity(barcode: "4820000000017", name: "Olive Oil", brand: "MockBrand")
        let withoutBarcode = IngredientIdentity(barcode: nil, name: "olive  oil", brand: "mockbrand")
        XCTAssertTrue(withBarcode.matches(withoutBarcode),
                      "Without a barcode the key is the case/whitespace-normalised (name, brand) — barcode " +
                          "comparison requires BOTH sides to carry one; a one-sided barcode falls back to the " +
                          "name+brand key.")
    }

    func test_doesNotMatch_theSameName_withAndWithoutABrand() {
        let nilBrand = IngredientIdentity(barcode: nil, name: "Cream 20%", brand: nil)
        let branded = IngredientIdentity(barcode: nil, name: "Cream 20%", brand: "MockDairy")
        XCTAssertFalse(nilBrand.matches(branded),
                       "(name, brand) is a composite key — a branded product is a different identity from a generic " +
                           "one with the same name.")
    }
}
