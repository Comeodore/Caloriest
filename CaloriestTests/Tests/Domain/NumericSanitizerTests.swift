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

    func test_sanitize_intDigitCap4_fiveDigits_dropsLastDigit_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("22222", maxIntDigits: 4, precision: 0),
            "2222",
            "Spec: integer part capped to maxIntDigits=4 characters. " +
                "Mutant: off-by-one or missing prefix() returns '22222' — the core bug this sanitizer fixes."
        )
    }

    func test_sanitize_intDigitCap3_fourDigits_dropsLast_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("2222", maxIntDigits: 3, precision: 0),
            "222",
            "Spec: maxIntDigits=3 caps the Onboarding Body field ('220.0' scenario, integer part). " +
                "Mutant: cap ignored → '2222' — Body field shows 4 digits and layout wraps."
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

    func test_sanitize_maxIntDigitsZero_flooredToOne_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("99", maxIntDigits: 0, precision: 0),
            "9",
            "Spec: 'maxIntDigits is floored to 1 (values ≤ 0 behave as 1)'. " +
                "Mutant: floor not applied → prefix(0) returns '' or prefix(-0) crashes."
        )
    }

    func test_sanitize_maxIntDigitsNegative_flooredToOne_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("55", maxIntDigits: -5, precision: 0),
            "5",
            "Spec: maxIntDigits floored to 1 for any value ≤ 0 including negatives. " +
                "Mutant: negative cap value passed to prefix() crashes (Swift precondition) or returns ''."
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

    func test_sanitize_cookedSiteConfig_exactlyFiveDigits_boundary_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("12345", maxIntDigits: 5, precision: 0),
            "12345",
            "Spec / plan table: cooked-weight site maxIntDigits=5, precision=0. '12345' is the boundary; " +
                "must pass unchanged. Mutant: prefix(4) → '1234'."
        )
    }

    func test_sanitize_macroSiteConfig_precisionTwo_exactBoundary_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("123.45", maxIntDigits: 3, precision: 2),
            "123.45",
            "Spec / plan table: CustomMacroField site maxIntDigits=3, precision=2. '123.45' is both int and " +
                "fractional boundary — must pass unchanged. Mutant: either cap cuts it."
        )
    }

    func test_sanitize_macroSiteConfig_overCap_bothCapsTruncate_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("1234.567", maxIntDigits: 3, precision: 2),
            "123.56",
            "Spec: int cap and fractional cap are independent; both fire on this input. " +
                "'1234' → prefix(3) = '123'; '567' → prefix(2) = '56'. " +
                "Mutant: either cap missing returns '1234.56' or '123.567'."
        )
    }

    func test_sanitize_macroSiteConfig_precisionOne_boundary999point9_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("999.9", maxIntDigits: 3, precision: 1),
            "999.9",
            "Plan §A: CustomMacroField site changed to maxIntDigits=3, precision=1 (was precision=2). " +
                "'999.9' is the new boundary — integer '999' is 3 digits, decimal '9' is 1 digit → pass unchanged. " +
                "Mutant: precision=2 would still pass '999.9' (no difference here); " +
                "precision=0 would drop decimal → '999' (misses the half-gram)."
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

    func test_sanitize_productGramsSiteConfig_maxPlaceholder999_intExactlyThree_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("999", maxIntDigits: 3, precision: 1),
            "999",
            "Plan §A: product portion grams site maxIntDigits=3, precision=1. " +
                "'999' is the exact integer-part boundary (cap=999); must pass unchanged. " +
                "Mutant: off-by-one prefix(2) → '99'."
        )
    }

    func test_sanitize_productGramsSiteConfig_decimalInput_preservedWithOnePrecision_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("100.5", maxIntDigits: 3, precision: 1),
            "100.5",
            "Plan §A: product portion grams site (maxIntDigits=3, precision=1). " +
                "'100.5' — integer part '100' is exactly 3 digits, decimal '5' is 1 digit → '100.5' unchanged. " +
                "Mutant: precision=0 would strip '.5' → '100'."
        )
    }

    func test_sanitize_productGramsSiteConfig_fourIntDigits_truncatesToThree_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("1000.5", maxIntDigits: 3, precision: 1),
            "100.5",
            "Plan §A: product portion grams site (maxIntDigits=3, precision=1). " +
                "'1000.5' — integer part '1000' → prefix(3)='100'; decimal '5' → '100.5'. " +
                "Mutant: missing int cap → '1000.5' passes through (value > softCapGrams would rely on VM clamp only)."
        )
    }

    func test_sanitize_customKcalSiteConfig_exactlyFourIntDigits_precision1_expectedFromSpec() {
        XCTAssertEqual(
            NumericSanitizer.sanitize("9999.9", maxIntDigits: 4, precision: 1),
            "9999.9",
            "Plan §A: custom product kcal site maxIntDigits=4, precision=1. " +
                "'9999.9' — integer part '9999' is 4 digits, decimal '9' is 1 digit → pass unchanged. " +
                "Mutant: precision=0 drops '.9' → '9999'; precision=2 would allow more decimals."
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
