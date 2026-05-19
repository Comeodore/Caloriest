import Foundation
import OSLog
@preconcurrency import FirebaseFirestore

struct ProfileRepository {
    nonisolated(unsafe) let db: Firestore

    nonisolated static let logger = Logger(subsystem: "com.caloriest.app", category: "Repository.Profile")

    nonisolated init(db: Firestore = Firestore.firestore()) {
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

        Self.logger.info("commitOnboarding.batch.commit start: uid=\(uid, privacy: .private) username=\(username, privacy: .private) day=\(today.iso, privacy: .public)")
        do {
            try await batch.commit()
            Self.logger.notice("commitOnboarding.batch.commit success: uid=\(uid, privacy: .private)")
        } catch let error as NSError {

            if error.domain == FirestoreErrorDomain {
                switch error.code {
                case FirestoreErrorCode.permissionDenied.rawValue,
                     FirestoreErrorCode.alreadyExists.rawValue:
                    Self.logger.notice("commitOnboarding usernameTaken bounce: code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)")
                    throw CommitError.usernameTaken
                default:
                    Self.logger.error("commitOnboarding.batch.commit failed: code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)")
                    throw CommitError.networkFailure(error)
                }
            }
            Self.logger.error("commitOnboarding.batch.commit failed: domain=\(error.domain, privacy: .public) code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)")
            throw CommitError.networkFailure(error)
        } catch let claimError as UsernameError {

            Self.logger.error("commitOnboarding claim build failed: \(String(describing: claimError), privacy: .public)")
            throw CommitError.networkFailure(claimError as NSError)
        }
    }

    func observeUser(uid: String) -> AsyncStream<AppUser?> {
        let ref = db.document("users/\(uid)")
        return AsyncStream { continuation in

            Self.logger.info("observeUser.attach uid=\(uid, privacy: .private)")
            let registration = ref.addSnapshotListener { snapshot, error in
                if let error {
                    Self.logger.error("observeUser.fire error uid=\(uid, privacy: .private) msg=\(error.localizedDescription, privacy: .public)")
                    continuation.yield(nil)
                    return
                }
                if let snapshot, snapshot.exists {
                    Self.logger.debug("observeUser.fire exists=true uid=\(uid, privacy: .private) cached=\(snapshot.metadata.isFromCache, privacy: .public)")
                    continuation.yield(try? snapshot.data(as: AppUser.self))
                } else {
                    Self.logger.debug("observeUser.fire exists=false uid=\(uid, privacy: .private)")
                    continuation.yield(nil)
                }
            }
            continuation.onTermination = { _ in
                Self.logger.info("observeUser.detach uid=\(uid, privacy: .private)")
                registration.remove()
            }
        }
    }
}
