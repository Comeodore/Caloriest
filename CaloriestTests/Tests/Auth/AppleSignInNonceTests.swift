import XCTest
@testable import Caloriest

@MainActor
final class AppleSignInNonceTests: BaseTestCase {

    func test_hashed_isTheLowerCaseHexSHA256_ofTheNonce() {
        XCTAssertEqual(AppleSignIn.hashed("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
                       "FIPS 180-2 test vector: SHA-256(\"abc\"). Apple gets the hash, the server gets the raw nonce.")
    }

    func test_hashed_ofTheEmptyText_isThePublishedVector() {
        XCTAssertEqual(AppleSignIn.hashed(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
                       "The published SHA-256 of the empty message.")
    }

    func test_hashed_is64LowerCaseHexDigits() {
        let hash = AppleSignIn.hashed(AppleSignIn.newNonce())

        XCTAssertEqual(hash.count, 64, "SHA-256 is 32 bytes, 64 hex digits.")
        XCTAssertEqual(hash, hash.lowercased(), "Apple compares the nonce claim as lower-case hex.")
        XCTAssertTrue(hash.allSatisfy(\.isHexDigit))
    }

    func test_newNonce_isAtLeast32Characters() {
        XCTAssertGreaterThanOrEqual(AppleSignIn.newNonce().count, 32, "A nonce shorter than 32 characters is guessable.")
    }

    func test_newNonce_givesADifferentValueEveryTime() {
        let nonces = (0..<50).map { _ in AppleSignIn.newNonce() }

        XCTAssertEqual(Set(nonces).count, 50, "A nonce is used once: every sign-in gets its own.")
    }
}
