import FirebaseCore
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class ProfileRepositoryCommitTests: FirestoreTestCase {

    func test_batchUserDocPath_matchesSpec5_4() {
        let uid = "test-uid-abc"
        let userRef = FirestorePaths.userDoc(testFirestore, uid)
        XCTAssertEqual(userRef.path, "users/\(uid)",
                       "CLAUDE.md §5.4 batch write 1: users/{uid} path must match exactly; catches wrong collection name")
    }

    func test_batchPrivateProfilePath_matchesSpec5_4() {
        let uid = "test-uid-abc"
        let profileRef = FirestorePaths.privateProfile(testFirestore, uid)
        XCTAssertEqual(profileRef.path, "users/\(uid)/private/profile",
                       "CLAUDE.md §5.4 batch write 2: users/{uid}/private/profile path; catches wrong subcollection or doc name")
    }

    func test_batchWeightsPath_matchesSpec5_4() throws {
        let uid = "test-uid-abc"
        let today = try XCTUnwrap(CalendarDay(iso: "2026-06-20"),
                                  "CalendarDay(iso: '2026-06-20') must parse — known-valid ISO date")
        let weightRef = FirestorePaths.weights(testFirestore, uid).document(today.iso)
        XCTAssertEqual(weightRef.path, "users/\(uid)/weights/2026-06-20",
                       "CLAUDE.md §5.4 batch write 3: users/{uid}/weights/{today.iso} path; catches wrong date format or collection name")
    }

    func test_batchTargetPathConstants_matchSpec5_4() {
        XCTAssertEqual(FirestorePaths.usersCollection, "users",
                       "Pre-condition: usersCollection is 'users'")
        XCTAssertEqual(FirestorePaths.privateCollection, "private",
                       "CLAUDE.md §5.4: private subcollection is named 'private'")
        XCTAssertEqual(FirestorePaths.privateProfileDoc, "profile",
                       "CLAUDE.md §5.4: private profile document is named 'profile'")
        XCTAssertEqual(FirestorePaths.weightsCollection, "weights",
                       "CLAUDE.md §5.4: weights subcollection is named 'weights'")
    }
}
