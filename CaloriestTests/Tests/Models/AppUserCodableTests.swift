import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class AppUserCodableTests: FirestoreTestCase {

    func test_appUser_roundTrip_preservesRequiredFields_perSchema6() throws {
        let original = AppUser.makeMock(
            displayName: "Alice",
            profileComplete: true
        )
        let decoded = try firestoreRoundTrip(original, documentPath: "users/alice-uid")
        XCTAssertEqual(decoded.displayName, "Alice",
                       "CLAUDE.md §6: displayName round-trips correctly")
        XCTAssertEqual(decoded.profileComplete, true,
                       "CLAUDE.md §6: profileComplete round-trips correctly")
    }

    func test_appUser_decode_displayNameNil_whenKeyAbsent() throws {
        let dict: [String: Any] = [
            "profileComplete": false,
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: AppUser.self,
                                              documentPath: "users/charlie-uid")
        XCTAssertNil(decoded.displayName,
                     "CLAUDE.md §6: displayName is optional; absent key → nil")
    }

    func test_appUser_encode_includesProfileCompleteField_inOutput_perSchema6() throws {
        let user = AppUser.makeMock(
            displayName: "Diana",
            profileComplete: true
        )
        let dict = try Firestore.Encoder().encode(user)
        XCTAssertNotNil(dict["profileComplete"],
                        "CLAUDE.md §6: profileComplete field must be present in encoded output")
    }

    func test_appUser_encode_doesNotIncludeUsernameField_perSchema6() throws {
        let user = AppUser.makeMock(displayName: "Eve", profileComplete: true)
        let dict = try Firestore.Encoder().encode(user)
        XCTAssertNil(dict["username"],
                     "CLAUDE.md §6 (2026-06-20): username removed from AppUser; encoded dict must not contain 'username' key")
    }

    func test_appUser_decode_legacyDocWithUsername_decodesSuccessfully_perSchema6() throws {
        let dict: [String: Any] = [
            "username": "alice_legacy",
            "profileComplete": true,
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: AppUser.self, documentPath: "users/legacy-uid")
        XCTAssertTrue(decoded.profileComplete,
                      "CLAUDE.md §6: legacy doc with 'username' field must decode; username key is simply ignored")
    }

    func test_appUser_profileComplete_defaultsFalse_perSchema6() throws {
        let dict: [String: Any] = [
            "createdAt": NSNull(),
            "updatedAt": NSNull()
        ]
        let decoded = try firestoreDecodeDict(dict, as: AppUser.self, documentPath: "users/new-uid")
        XCTAssertFalse(decoded.profileComplete,
                       "CLAUDE.md §6: profileComplete absent in doc → defaults to false (not onboarded); catches initialising to true")
    }
}
