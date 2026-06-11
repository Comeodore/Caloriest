import XCTest
@testable import Caloriest

@MainActor
final class IngredientIdentityTests: BaseTestCase {

    func test_matches_bothBarcodesEqual_differentNames_barcodeWins_perSpec3Dedupe() {
        let scanned = IngredientIdentity(barcode: "4820000000017", name: "Chicken thigh", brand: "BrandA")
        let history = IngredientIdentity(barcode: "4820000000017", name: "Куряче стегно", brand: nil)
        XCTAssertTrue(scanned.matches(history),
                      "recipes.md §3: 'match by barcode when present' — the same EAN identifies the same product " +
                          "regardless of name/brand spelling differences between sources.")
    }

    func test_matches_bothBarcodesDifferent_sameNameBrand_doesNotMatch_perSpec3Precedence() {
        let lhs = IngredientIdentity(barcode: "4820000000017", name: "Milk", brand: "Brand")
        let rhs = IngredientIdentity(barcode: "4820000000099", name: "Milk", brand: "Brand")
        XCTAssertFalse(lhs.matches(rhs),
                       "PROTOTYPE_SPEC.md Validation: 'Dedupe key: barcode when present' — when BOTH sides carry " +
                           "a barcode, the barcode comparison is authoritative; identical names must not override differing EANs.")
    }

    func test_matches_oneSideMissingBarcode_fallsToNormalizedNameBrand_perSpec3() {
        let withBarcode = IngredientIdentity(barcode: "4820000000017", name: "Olive Oil", brand: "MockBrand")
        let withoutBarcode = IngredientIdentity(barcode: nil, name: "olive  oil", brand: "mockbrand")
        XCTAssertTrue(withBarcode.matches(withoutBarcode),
                      "recipes.md §3: 'else case/whitespace-normalised (name, brand)' — barcode comparison requires " +
                          "BOTH sides to carry one; a one-sided barcode falls back to the name+brand key.")
    }

    func test_matches_whitespaceOnlyBarcode_treatedAsAbsent_fallsToNameBrand() {
        let blankBarcode = IngredientIdentity(barcode: "   ", name: "Espresso", brand: nil)
        let noBarcode = IngredientIdentity(barcode: nil, name: "ESPRESSO", brand: nil)
        XCTAssertTrue(blankBarcode.matches(noBarcode),
                      "recipes.md §3 dedupe: a whitespace-only barcode is not a barcode — trimmedNonEmpty gates the " +
                          "barcode branch, so matching falls to the normalised name+brand key.")
    }

    func test_matches_caseAndWhitespaceNormalisation_perSpec3() {
        let lhs = IngredientIdentity(barcode: nil, name: "  Sweet   Potato  RAW ", brand: " Mock  Brand ")
        let rhs = IngredientIdentity(barcode: nil, name: "sweet potato raw", brand: "mock brand")
        XCTAssertTrue(lhs.matches(rhs),
                      "recipes.md §3: 'case/whitespace-normalised (name, brand)' — lowercasing + collapsing runs of " +
                          "whitespace must make these keys identical.")
    }

    func test_matches_nilBrand_equalsEmptyBrand_inNormalizedKey() {
        let nilBrand = IngredientIdentity(barcode: nil, name: "Vanilla Sugar", brand: nil)
        let emptyBrand = IngredientIdentity(barcode: nil, name: "Vanilla Sugar", brand: "")
        XCTAssertTrue(nilBrand.matches(emptyBrand),
                      "recipes.md §3 dedupe: brand is optional — nil and empty brand normalise to the same key " +
                          "so a brandless TK row matches a brandless history row.")
    }

    func test_matches_nilBrand_vsRealBrand_doesNotMatch() {
        let nilBrand = IngredientIdentity(barcode: nil, name: "Cream 20%", brand: nil)
        let branded = IngredientIdentity(barcode: nil, name: "Cream 20%", brand: "MockDairy")
        XCTAssertFalse(nilBrand.matches(branded),
                       "recipes.md §3 dedupe: (name, brand) is a composite key — a branded product is a different " +
                           "identity from a generic one with the same name.")
    }

    func test_matches_differentNames_noBarcodes_doesNotMatch() {
        let lhs = IngredientIdentity(barcode: nil, name: "Espresso", brand: nil)
        let rhs = IngredientIdentity(barcode: nil, name: "Americano", brand: nil)
        XCTAssertFalse(lhs.matches(rhs),
                       "recipes.md §3 dedupe: different normalised names are different ingredients.")
    }

    func test_normalized_lowercasesAndCollapsesWhitespace() {
        XCTAssertEqual(IngredientIdentity.normalized("  ChIcKeN   Thigh\tRaw "), "chicken thigh raw",
                       "recipes.md §3: normalisation = lowercase + whitespace runs collapsed to single spaces, trimmed.")
    }
}
