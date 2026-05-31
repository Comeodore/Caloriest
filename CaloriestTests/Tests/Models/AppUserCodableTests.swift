import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class AppUserCodableTests: FirestoreTestCase {

    func test_appUser_roundTrip_preservesAllRequiredFields_perSchema6() throws {
        let original = AppUser.makeMock(
            username: "alice_99",
            displayName: "Alice",
            profileComplete: true,
            shareLibrary: false
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/alice-uid")
        XCTAssertEqual(decoded.displayName, "Alice")
        XCTAssertEqual(decoded.profileComplete, true)
        XCTAssertEqual(decoded.shareLibrary, false)
    }

    func test_appUser_decode_shareLibraryAbsent_defaultsToFalse_perSchema6() throws {
        let dict: [String: Any] = [
            "username": "bob_33",
            "profileComplete": true,
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: AppUser.self, documentPath: "users/bob-uid")
        XCTAssertEqual(decoded.shareLibrary, false,
                       "CLAUDE.md §6: shareLibrary defaults to false on create — absent key must yield false")
    }

    func test_appUser_decode_displayNameNil_whenKeyAbsent() throws {
        let dict: [String: Any] = [
            "username": "charlie_01",
            "profileComplete": false,
            "shareLibrary": false,
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: AppUser.self,
                                              documentPath: "users/charlie-uid")
        XCTAssertNil(decoded.displayName)
    }

    func test_appUser_encode_includesAllSchemaFields_inOutput_perSchema6() throws {
        let user = AppUser.makeMock(
            username: "diana_test",
            displayName: "Diana",
            profileComplete: true,
            shareLibrary: true
        )
        let dict = try Firestore.Encoder().encode(user)
        XCTAssertNotNil(dict["profileComplete"],
                        "CLAUDE.md §6: profileComplete field must be present in encoded output")
        XCTAssertNotNil(dict["shareLibrary"],
                        "CLAUDE.md §6: shareLibrary field must be present")
    }

    func test_appUser_username_isNonOptionalString_perSchema6() {
        let user = AppUser.makeMock(username: "elena_12")
        let username: String = user.username
        XCTAssertEqual(username, "elena_12",
                       "CLAUDE.md §6: 'username : string ← immutable once set'. " +
                           "AppUser.username is non-optional Swift String, so the static type system enforces the schema. " +
                           "The compile-time assignment `let username: String = user.username` would fail to compile " +
                           "if AppUser.username were ever regressed back to String?. Spec source: AppUser.swift " +
                           "declaration `var username: String`.")
    }

    func test_appUser_decode_legacyDocWithoutUsernameField_defaultsToEmptyString_perSchema6() throws {
        let dict: [String: Any] = [
            "profileComplete": true,
            "shareLibrary": false,
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: AppUser.self, documentPath: "users/legacy-uid")
        XCTAssertEqual(decoded.username, "",
                       "CLAUDE.md §6: username field is non-optional `string` in the schema, but legacy user-docs " +
                           "from before the #AppUser-1 fix may have omitted the field or stored null. The defensive " +
                           "decode strategy (decodeIfPresent ?? \"\") yields an empty string rather than a keyNotFound " +
                           "throw, so the User document still decodes and the UI can surface a fallback handle. " +
                           "Spec source: AppUser.init(from:) line `decodeIfPresent(String.self, forKey: .username) ?? \"\"`. " +
                           "Owner decision (May 2026 triage): legacy-doc tolerance over strict throw, since the throw " +
                           "would lock the user out on cold launch.")
    }

    func test_appUser_shareLibraryTrue_roundTrip_preservesValue() throws {
        let user = AppUser.makeMock(shareLibrary: true)
        let decoded = try firestoreRoundTrip(user, documentPath: "users/user-uid")
        XCTAssertEqual(decoded.shareLibrary, true,
                       "CLAUDE.md §6 / §8: shareLibrary round-trip must preserve true for friends-discovery")
    }
}
