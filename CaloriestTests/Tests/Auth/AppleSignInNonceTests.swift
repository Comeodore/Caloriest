import XCTest
@testable import Caloriest

@MainActor
final class AppleSignInNonceTests: BaseTestCase {

    func test_hashed_isTheLowerCaseHexSHA256_ofTheNonce() {
        XCTAssertEqual(AppleSignIn.hashed("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
                       "FIPS 180-2 test vector: SHA-256(\"abc\"). Apple gets the hash, the server gets the raw nonce.")
    }

    func test_newNonce_givesADifferentValueEveryTime() {
        let nonces = (0..<50).map { _ in AppleSignIn.newNonce() }

        XCTAssertEqual(Set(nonces).count, 50, "A nonce is used once: every sign-in gets its own.")
    }
}
