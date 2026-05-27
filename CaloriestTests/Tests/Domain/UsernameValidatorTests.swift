@testable import Caloriest
import XCTest

@MainActor
final class UsernameValidatorTests: BaseTestCase {

    func test_pattern_matchesSpec_regex() {
        XCTAssertEqual(UsernameValidator.pattern, "^[a-z][a-z0-9_]{2,19}$")
    }

    func test_isWellFormed_minimumLength3_isValid() {
        XCTAssertTrue(UsernameValidator.isWellFormed("abc"))
    }

    func test_isWellFormed_twoChars_isInvalid_spec5_3() {
        XCTAssertFalse(UsernameValidator.isWellFormed("ab"))
    }

    func test_isWellFormed_oneChar_isInvalid() {
        XCTAssertFalse(UsernameValidator.isWellFormed("a"))
    }

    func test_isWellFormed_emptyString_isInvalid() {
        XCTAssertFalse(UsernameValidator.isWellFormed(""))
    }

    func test_isWellFormed_exactlyTwentyChars_isValid() {
        let twentyChars = "abcdefghijklmnopqrst"
        XCTAssertEqual(twentyChars.count, 20)
        XCTAssertTrue(UsernameValidator.isWellFormed(twentyChars))
    }

    func test_isWellFormed_twentyOneChars_isInvalid() {
        let twentyOneChars = "abcdefghijklmnopqrstu"
        XCTAssertEqual(twentyOneChars.count, 21)
        XCTAssertFalse(UsernameValidator.isWellFormed(twentyOneChars))
    }

    func test_isWellFormed_mustStartWithLetter_notDigit() {
        XCTAssertFalse(UsernameValidator.isWellFormed("1abc"))
        XCTAssertFalse(UsernameValidator.isWellFormed("_abc"))
    }

    func test_isWellFormed_allowsDigitsAfterFirstChar() {
        XCTAssertTrue(UsernameValidator.isWellFormed("a12"))
        XCTAssertTrue(UsernameValidator.isWellFormed("abc123"))
    }

    func test_isWellFormed_allowsUnderscoreAfterFirstChar() {
        XCTAssertTrue(UsernameValidator.isWellFormed("a_b"))
        XCTAssertTrue(UsernameValidator.isWellFormed("abc_def"))
    }

    func test_isWellFormed_uppercaseLetter_isInvalid() {
        XCTAssertFalse(UsernameValidator.isWellFormed("Abc"))
        XCTAssertFalse(UsernameValidator.isWellFormed("ABC"))
    }

    func test_isWellFormed_withSpaces_isInvalid() {
        XCTAssertFalse(UsernameValidator.isWellFormed("abc def"))
        XCTAssertFalse(UsernameValidator.isWellFormed("abc "))
    }

    func test_isWellFormed_withSpecialChars_isInvalid() {
        XCTAssertFalse(UsernameValidator.isWellFormed("abc!"))
        XCTAssertFalse(UsernameValidator.isWellFormed("abc.def"))
        XCTAssertFalse(UsernameValidator.isWellFormed("abc-def"))
    }

    func test_normalize_lowercasesInput() {
        XCTAssertEqual(UsernameValidator.normalize("ABC"), "abc")
        XCTAssertEqual(UsernameValidator.normalize("Hello"), "hello")
    }

    func test_normalize_stripsSpaces_spec5_3() {
        XCTAssertEqual(UsernameValidator.normalize("foo bar"), "foobar")
    }

    func test_normalize_stripsSpecialChars_spec5_3() {
        XCTAssertEqual(UsernameValidator.normalize("Foo Bar!"), "foobar")
    }

    func test_normalize_stripsHyphensAndDots() {
        XCTAssertEqual(UsernameValidator.normalize("foo-bar.baz"), "foobarbaz")
    }

    func test_normalize_keepsUnderscores() {
        XCTAssertEqual(UsernameValidator.normalize("foo_bar"), "foo_bar")
    }

    func test_normalize_keepsDigits() {
        XCTAssertEqual(UsernameValidator.normalize("foo99"), "foo99")
    }

    func test_normalize_capsAt20Chars_spec5_3() {
        let input = String(repeating: "a", count: 30)
        let result = UsernameValidator.normalize(input)
        XCTAssertEqual(result.count, 20)
    }

    func test_normalize_stripsLeadingAndTrailingWhitespace() {
        XCTAssertEqual(UsernameValidator.normalize("  abc  "), "abc")
    }

    func test_normalize_emptyString_returnsEmpty() {
        XCTAssertEqual(UsernameValidator.normalize(""), "")
    }

    func test_normalize_unicodeNonAscii_stripped() {
        XCTAssertEqual(UsernameValidator.normalize("héllo"), "hllo")
        XCTAssertEqual(UsernameValidator.normalize("über"), "ber")
    }
}
