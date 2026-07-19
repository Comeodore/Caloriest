import XCTest
@testable import Caloriest

@MainActor
final class BarcodeFormatTests: BaseTestCase {

    func test_gtin14_ean13_5449000030856_padsToFourteenWithOneLeadingZero() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("5449000030856"),
            "05449000030856",
            "Spec: proxy canonical rule 'c.zfill(14) if c.isdigit() and len(c) <= 14' — a 13-digit EAN-13 gets " +
                "exactly one leading zero. " +
                "Mutant: off-by-one padding (2 zeros, or none) would break barcode matching against the wire form."
        )
    }

    func test_gtin14_alreadyFourteenDigits_returnsUnchanged() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("05449000030856"),
            "05449000030856",
            "Spec: zfill(14) on a string already 14 chars long is a no-op. " +
                "Mutant: an unconditional extra zero prepended would produce a 15-char string."
        )
    }

    func test_gtin14_ean8_12345678_padsWithSixZeros() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("12345678"),
            "00000012345678",
            "Spec: an 8-digit EAN-8 pads with 14-8=6 leading zeros. " +
                "Mutant: a fixed zero count regardless of input length would misalign shorter/longer codes."
        )
    }

    func test_gtin14_surroundingWhitespace_trimmedBeforePadding() {
        XCTAssertEqual(
            BarcodeFormat.gtin14(" 5449000030856 "),
            "05449000030856",
            "Spec: 'c = code.strip()' trims BEFORE the digit/length check. " +
                "Mutant: a missing trim would fail the digits-only match (leading/trailing space) and return the " +
                "raw untrimmed string instead of padding it."
        )
    }

    func test_gtin14_nonDigitSlug_returnedTrimmedUnchanged() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("novus02850029000000"),
            "novus02850029000000",
            "Spec: 'c.isdigit()' is False for a string containing letters — returned trimmed but otherwise " +
                "unchanged. " +
                "Mutant: a naive zfill applied regardless of digit-ness would corrupt a legacy retailer slug barcode."
        )
    }

    func test_gtin14_fifteenDigits_exceedsFourteen_returnedUnchanged() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("123456789012345"),
            "123456789012345",
            "Spec: 'len(c) <= 14' — a 15-digit code fails the length check and is returned unchanged. " +
                "Mutant: an unconditional zfill(14) would truncate, crash on a negative repeat count, or otherwise " +
                "corrupt a code longer than the canonical GTIN-14 width."
        )
    }

    func test_gtin14_emptyString_returnedUnchanged() {
        XCTAssertEqual(
            BarcodeFormat.gtin14(""),
            "",
            "Spec: Python's ''.isdigit() is False, so an empty trimmed string fails the digits check and passes " +
                "through unchanged. " +
                "Mutant: a regex allowing zero digits ({0,14} instead of {1,14}) would wrongly zfill an empty " +
                "string to 14 zeros."
        )
    }

    func test_gtin14_singleDigit_padsWithThirteenZeros() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("5"),
            "00000000000005",
            "Spec: a 1-digit code is the minimum digits-only case; zfill(14) prepends 13 zeros. " +
                "Mutant: a boundary miscount on the shortest allowed input would produce a 13- or 15-char result."
        )
    }

    func test_gtin14_whitespaceOnlyInput_trimsToEmpty_returnedUnchanged() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("   "),
            "",
            "Spec: strip() reduces whitespace-only input to an empty string, which then fails the digits check " +
                "and returns unchanged (empty). " +
                "Mutant: skipping the trim step would return the untrimmed spaces instead of empty."
        )
    }

    func test_gtin14_digitsWithEmbeddedNonDigit_returnedTrimmedUnchanged() {
        XCTAssertEqual(
            BarcodeFormat.gtin14("544-9000030856"),
            "544-9000030856",
            "Spec: a hyphen inside an otherwise numeric-looking code fails 'c.isdigit()' entirely — the WHOLE " +
                "string must match, not just a digit run within it. " +
                "Mutant: a match that only requires digits somewhere (prefix/contains) instead of a whole-string " +
                "match would still zfill the digit-only portion and corrupt the code."
        )
    }
}
