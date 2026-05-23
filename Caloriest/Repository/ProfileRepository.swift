@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

struct ProfileRepository {

    enum CommitError: Error, Equatable {
        case usernameTaken
        case usernamePermissionDenied
        case invalidClaim(UsernameError)
        case networkFailure(NSError)

        static func == (lhs: CommitError, rhs: CommitError) -> Bool {
            switch (lhs, rhs) {
            case (.usernameTaken, .usernameTaken),
                 (.usernamePermissionDenied, .usernamePermissionDenied):
                true
            case let (.invalidClaim(a), .invalidClaim(b)):
                a == b
            case let (.networkFailure(a), .networkFailure(b)):
                a.domain == b.domain && a.code == b.code
            default:
                false
            }
        }
    }

    nonisolated static let logger = Logger(subsystem: "com.caloriest.app", category: "Repository.Profile")

    nonisolated(unsafe) let db: Firestore

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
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

        Self.logger
            .info(
                "[Profile] commitOnboarding.batch.commit start: uid=\(uid, privacy: .private) username=\(username, privacy: .private) day=\(today.iso, privacy: .public)"
            )
        do {
            try await batch.commit()
            Self.logger.notice("[Profile] commitOnboarding.batch.commit success: uid=\(uid, privacy: .private)")
        } catch let error as NSError {

            if error.domain == FirestoreErrorDomain {
                switch error.code {
                case FirestoreErrorCode.permissionDenied.rawValue,
                     FirestoreErrorCode.alreadyExists.rawValue:
                    Self.logger
                        .notice(
                            "[Profile] commitOnboarding usernameTaken bounce: code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                        )
                    throw CommitError.usernameTaken
                default:
                    Self.logger
                        .error(
                            "[Profile] commitOnboarding.batch.commit failed: code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                        )
                    throw CommitError.networkFailure(error)
                }
            }
            Self.logger
                .error(
                    "[Profile] commitOnboarding.batch.commit failed: domain=\(error.domain, privacy: .public) code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw CommitError.networkFailure(error)
        } catch let claimError as UsernameError {
            Self.logger.error("[Profile] commitOnboarding claim build failed: \(String(describing: claimError), privacy: .public)")
            throw CommitError.invalidClaim(claimError)
        }
    }

    func purgeUserData(uid: String) async throws {
        Self.logger.info("[Profile] purgeUserData start uid=\(uid, privacy: .private)")
        let userRef = db.collection("users").document(uid)

        let username: String?
        do {
            let userSnap = try await userRef.getDocument()
            username = userSnap.data()?["username"] as? String
        } catch {
            Self.logger
                .error("[Profile] purgeUserData read user doc failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }

        let subcollections = ["private", "weights", "diary", "foods", "dishes", "checkins"]
        for name in subcollections {
            try await deleteAllDocs(in: userRef.collection(name), label: name, uid: uid)
        }

        try await userRef.delete()
        Self.logger.notice("[Profile] purgeUserData users/{uid} deleted uid=\(uid, privacy: .private)")

        if let username, !username.isEmpty {
            try await db.collection("usernames").document(username).delete()
            Self.logger
                .notice(
                    "[Profile] purgeUserData usernames/{name} deleted username=\(username, privacy: .private)"
                )
        } else {
            Self.logger.notice("[Profile] purgeUserData no username on user doc; skipped usernames delete")
        }
    }

    private func deleteAllDocs(in query: Query, label: String, uid: String) async throws {
        let pageSize = 400
        var totalDeleted = 0
        while true {
            let snap = try await query.limit(to: pageSize).getDocuments()
            if snap.documents.isEmpty { break }
            let batch = db.batch()
            for doc in snap.documents {
                batch.deleteDocument(doc.reference)
            }
            try await batch.commit()
            totalDeleted += snap.documents.count
            if snap.documents.count < pageSize { break }
        }
        Self.logger
            .info(
                "[Profile] purgeUserData purged subcollection=\(label, privacy: .public) count=\(totalDeleted, privacy: .public) uid=\(uid, privacy: .private)"
            )
    }

    func observeUser(uid: String) -> AsyncStream<AppUser?> {
        let ref = db.document("users/\(uid)")
        return AsyncStream { continuation in

            Self.logger.info("[Profile] observeUser.attach uid=\(uid, privacy: .private)")
            let registration = ref.addSnapshotListener { snapshot, error in
                if let error {
                    Self.logger
                        .error(
                            "[Profile] observeUser.fire error uid=\(uid, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                        )
                    continuation.yield(nil)
                    return
                }
                if let snapshot, snapshot.exists {
                    Self.logger
                        .debug(
                            "[Profile] observeUser.fire exists=true uid=\(uid, privacy: .private) cached=\(snapshot.metadata.isFromCache, privacy: .public)"
                        )
                    continuation.yield(try? snapshot.data(as: AppUser.self))
                } else {
                    Self.logger.debug("[Profile] observeUser.fire exists=false uid=\(uid, privacy: .private)")
                    continuation.yield(nil)
                }
            }
            continuation.onTermination = { _ in
                Self.logger.info("[Profile] observeUser.detach uid=\(uid, privacy: .private)")
                registration.remove()
            }
        }
    }
}
