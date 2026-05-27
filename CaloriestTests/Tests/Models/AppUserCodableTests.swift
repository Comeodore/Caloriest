@testable import Caloriest
import CaloriestShared
@preconcurrency import FirebaseFirestore
import XCTest

@MainActor
final class AppUserCodableTests: BaseTestCase {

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
        XCTExpectFailure(
            "CLAUDE.md §6: shareLibrary defaults to false on create — absent key must yield false. " +
            "Firestore.Decoder does NOT honor Swift property default values (shareLibrary: Bool = false). " +
            "Bug #AppUser-2: add custom init(from:) to AppUser that decodes shareLibrary with " +
            "a false fallback when the key is absent, so legacy documents written before the field " +
            "was added to the schema decode correctly."
        ) {
            let dict: [String: Any] = [
                "username": "bob_33",
                "profileComplete": true,
                "createdAt": NSNull(),
                "updatedAt": NSNull()
            ]
            do {
                let decoded = try firestoreDecodeDict(dict, as: AppUser.self, documentPath: "users/bob-uid")
                XCTAssertEqual(decoded.shareLibrary, false,
                    "CLAUDE.md §6: shareLibrary defaults to false on create — absent key must yield false")
            } catch {
                XCTFail("Decoding failed with error: \(error) — Bug #AppUser-2: AppUser must not throw " +
                    "keyNotFound for absent shareLibrary key when schema default is false")
            }
        }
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

    func test_appUser_username_isNonOptional_perSchema6() {
        XCTExpectFailure(
            "CLAUDE.md §6: username is declared as 'string' (non-optional) in the Firestore schema. " +
            "Production AppUser.username is Swift String? — can be nil, but schema forbids it. " +
            "Bug #AppUser-1: change AppUser.username from String? to String."
        ) {
            let mirror = Mirror(reflecting: AppUser.makeMock(username: "elena_12"))
            let usernameProp = mirror.children.first { $0.label == "username" }
            let usernameValue = usernameProp?.value
            XCTAssertNotNil(usernameValue, "username property must exist")
            XCTAssertFalse(
                usernameValue is String?,
                "CLAUDE.md §6: AppUser.username should be non-optional String per schema. " +
                "Currently String? which allows nil — violates the schema invariant."
            )
        }
    }

    func test_appUser_shareLibraryTrue_roundTrip_preservesValue() throws {
        let user = AppUser.makeMock(shareLibrary: true)
        let decoded = try firestoreRoundTrip(user, documentPath: "users/user-uid")
        XCTAssertEqual(decoded.shareLibrary, true,
            "CLAUDE.md §6 / §8: shareLibrary round-trip must preserve true for friends-discovery")
    }
}
