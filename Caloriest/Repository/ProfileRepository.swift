import Foundation
@preconcurrency import FirebaseFirestore

struct ProfileRepository {
    let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    enum CommitError: Error, Equatable, Sendable {

        case usernameTaken

        case usernamePermissionDenied

        case networkFailure(NSError)

        static func == (lhs: CommitError, rhs: CommitError) -> Bool {
            switch (lhs, rhs) {
            case (.usernameTaken, .usernameTaken),
                 (.usernamePermissionDenied, .usernamePermissionDenied):
                return true
            case (.networkFailure(let a), .networkFailure(let b)):
                return a.domain == b.domain && a.code == b.code
            default:
                return false
            }
        }
    }

    func commitOnboarding(
        uid: String,
        username: String,
        displayName: String?,
        profile: PrivateProfile,
        currentWeightKg: Double,
        today: CalendarDay,
        usernameRepo: UsernameRepository? = nil
    ) async throws {
        let usernameRepo = usernameRepo ?? UsernameRepository(db: db)
        let batch = db.batch()

        try usernameRepo.addClaimOperations(
            to: batch,
            username: username,
            uid: uid,
            displayName: displayName
        )

        let userRef = db.collection("users").document(uid)

        let profileRef = userRef.collection("private").document("profile")
        try batch.setData(from: profile, forDocument: profileRef, merge: false)

        let weightRef = userRef.collection("weights").document(today.iso)
        batch.setData(
            [
                "kg": currentWeightKg,
                "updatedAt": FieldValue.serverTimestamp()
            ],
            forDocument: weightRef
        )

        do {
            try await batch.commit()
        } catch let error as NSError {

            if error.domain == FirestoreErrorDomain {
                switch error.code {
                case FirestoreErrorCode.permissionDenied.rawValue,
                     FirestoreErrorCode.alreadyExists.rawValue:
                    throw CommitError.usernameTaken
                default:
                    throw CommitError.networkFailure(error)
                }
            }
            throw CommitError.networkFailure(error)
        } catch let claimError as UsernameError {

            throw CommitError.networkFailure(claimError as NSError)
        }
    }

    func observeUser(uid: String) -> AsyncStream<AppUser?> {
        let ref = db.document("users/\(uid)")
        return AsyncStream { continuation in

            nonisolated(unsafe) let registration = ref.addSnapshotListener { snapshot, _ in
                if let snapshot, snapshot.exists {
                    continuation.yield(try? snapshot.data(as: AppUser.self))
                } else {
                    continuation.yield(nil)
                }
            }
            continuation.onTermination = { _ in
                registration.remove()
            }
        }
    }
}
