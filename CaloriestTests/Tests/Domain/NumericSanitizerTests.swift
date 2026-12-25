import XCTest
@testable import Caloriest

@MainActor
final class NumericSanitizerTests: BaseTestCase {

    func test_sanitize_commaConvertedToDot_precision1_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("12,3", maxIntDigits: 3, precision: 1),
            "12.3",
            "Spec: comma→dot normalization before filtering. Mutant: missing replace keeps comma, dot never found, " +
                "tail never split off, returns '123' (comma filtered, fraction lost)."
        )
    }

    func test_sanitize_precisionZero_dropsDotFromInput22Dot_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("22.", maxIntDigits: 4, precision: 0),
            "22",
            "Spec: precision<=0 ⇒ integer-only; dot is not kept. " +
                "Mutant: precision-0 path skips dot strip → returns '22.' which breaks Double parsing."
        )
    }

    func test_sanitize_precisionZero_dropsFraction_input2Dot5_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("2.5", maxIntDigits: 4, precision: 0),
            "2",
            "Spec: precision<=0 drops both dot and fractional digits. " +
                "Mutant: fraction leaks through → '25' (dot stripped but digits kept) or '2.5' (nothing stripped)."
        )
    }

    func test_sanitize_precisionZero_leadingDotInput_returnsEmpty_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize(".5", maxIntDigits: 4, precision: 0),
            "",
            "Spec: precision<=0 takes only the integer part before the dot; a leading dot means the integer part " +
                "is empty → ''. " +
                "Mutant: missing split step applies digitsOnly on the full string, returning '5' (fraction leaks)."
        )
    }

    func test_sanitize_precisionZero_multipleFractionalDigits_input12Dot99_returns12_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("12.99", maxIntDigits: 4, precision: 0),
            "12",
            "Spec: precision<=0 keeps only the integer part; all fractional digits after the dot are discarded. " +
                "Mutant: fraction leaks through → '1299' (dot stripped, both fractional digits kept)."
        )
    }

    func test_sanitize_fractionalCap1_threeFractDigits_truncated_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("12.345", maxIntDigits: 3, precision: 1),
            "12.3",
            "Spec: fractional part capped to precision=1 character. " +
                "Mutant: missing tail prefix() returns '12.345'."
        )
    }

    func test_sanitize_singleDotEnforced_secondDotDropped_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("1.2.3", maxIntDigits: 3, precision: 2),
            "1.23",
            "Spec: 'drops any second/extra dot'; only the first dot is the separator; characters after it " +
                "have their dot filtered and become the tail. " +
                "Mutant: second dot kept → '1.2.3' crashes any Double parser downstream."
        )
    }

    func test_sanitize_stripsLettersAndSymbols_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("ab12!@", maxIntDigits: 4, precision: 0),
            "12",
            "Spec: 'Keeps only digits and a single dot; drops … all other chars'. " +
                "Mutant: filter absent → 'ab12!@' reaches the binding and breaks Double parsing."
        )
    }

    func test_sanitize_pasteOverCapMixedString_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("ab220.0c", maxIntDigits: 3, precision: 1),
            "220.0",
            "Spec: realistic paste from clipboard; letters stripped, int cap=3 ('220' exactly 3 chars), " +
                "fractional cap=1 ('0'). " +
                "Mutant: letters kept → 'ab220.0c' or int cap triggers dropping → '22.0'."
        )
    }

    func test_sanitize_emptyString_returnsEmpty_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("", maxIntDigits: 4, precision: 1),
            "",
            "Spec: empty input → empty output. " +
                "Mutant: crash on empty or returns '.' from the dot-split path."
        )
    }

    func test_sanitize_onbSiteConfig_maxPlaceholder220Dot0_intPartExactlyThree_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("220.0", maxIntDigits: 3, precision: 1),
            "220.0",
            "Spec / plan table: Onboarding Body site precision=1, maxIntDigits=3 ('220.0' is the max placeholder). " +
                "'220' is exactly 3 chars — boundary must pass unchanged. " +
                "Mutant: strict-less-than cap would drop '0' from '220' → '22.0'."
        )
    }

    func test_sanitize_gramsSiteConfig_exactlyFourDigits_boundary_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("9999", maxIntDigits: 4, precision: 0),
            "9999",
            "Spec / plan table: grams site maxIntDigits=4, precision=0. '9999' is the exact boundary; " +
                "must pass unchanged. Mutant: off-by-one prefix(3) → '999'."
        )
    }

    func test_sanitize_multipleCommas_firstConvertedToDot_restDropped_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("1,2,3", maxIntDigits: 3, precision: 1),
            "1.2",
            "Spec: replacingOccurrences converts ALL commas to dots first → '1.2.3'; " +
                "then first dot is the decimal separator, second dot is dropped; " +
                "head='1', tail digits='23'.prefix(1)='2' → '1.2'. " +
                "Mutant: only first comma replaced → '1.2,3'; comma in tail is filtered → '1.23', " +
                "then precision cap → '1.2' (same result either way; test pins the correct derivation path)."
        )
    }

    func test_sanitize_dotOnlyInput_returnsDotWithEmptyHeadAndTail_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize(".", maxIntDigits: 3, precision: 1),
            ".",
            "Spec: '.' is kept as the allowed char; head='', tail='' → '.' is the result. " +
                "Mutant: dot stripped → '' or crash."
        )
    }

    func test_sanitize_leadingDot_emptyIntPart_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize(".5", maxIntDigits: 3, precision: 1),
            ".5",
            "Spec: leading dot → head='', tail='5'.prefix(1)='5' → '.5'. " +
                "Mutant: empty head check missing → crash or '5' (dot dropped)."
        )
    }

    func test_sanitize_zerosInFrontTakeNoRoomFromTheNumber() {
        XCTAssertEqual(NumericSanitizer.sanitize("015000", maxIntDigits: 5, precision: 0), "15000")
        XCTAssertEqual(NumericSanitizer.sanitize("0250", maxIntDigits: 3, precision: 1), "250")
        XCTAssertEqual(NumericSanitizer.sanitize("072.5", maxIntDigits: 3, precision: 1), "72.5")
    }

    func test_sanitize_aLoneZeroStays() {
        XCTAssertEqual(NumericSanitizer.sanitize("0", maxIntDigits: 3, precision: 1), "0")
        XCTAssertEqual(NumericSanitizer.sanitize("00", maxIntDigits: 3, precision: 1), "0")
        XCTAssertEqual(NumericSanitizer.sanitize("0.5", maxIntDigits: 3, precision: 1), "0.5")
    }
}
