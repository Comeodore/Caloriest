@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

protocol ProfileRepositoryProtocol {

    func commitOnboarding(
        uid: String,
        displayName: String?,
        profile: PrivateProfile,
        currentWeightKg: Double,
        today: CalendarDay
    ) async throws

    func updateDailyTarget(
        uid: String,
        dailyKcal: Int,
        macrosG: MacroTargetsG,
        macroSplit: MacroSplit
    ) async throws

    func purgeUserData(uid: String) async throws
}

struct ProfileRepository: ProfileRepositoryProtocol {

    enum CommitError: Error, Equatable {
        case networkFailure(NSError)

        static func == (lhs: CommitError, rhs: CommitError) -> Bool {
            switch (lhs, rhs) {
            case let (.networkFailure(a), .networkFailure(b)):
                a.matchesDomainAndCode(b)
            }
        }
    }

    nonisolated static let logger: Logger = .caloriest(.repositoryProfile)

    nonisolated(unsafe) let db: Firestore

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func commitOnboarding(
        uid: String,
        displayName: String?,
        profile: PrivateProfile,
        currentWeightKg: Double,
        today: CalendarDay
    ) async throws {
        let batch = db.batch()

        let userRef = FirestorePaths.userDoc(db, uid)
        var userData: [String: Any] = [
            "profileComplete": true,
            "createdAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if let displayName, !displayName.isEmpty {
            userData["displayName"] = displayName
        }
        batch.setData(userData, forDocument: userRef)

        let profileRef = FirestorePaths.privateProfile(db, uid)
        try batch.setData(from: profile, forDocument: profileRef, merge: false)

        let weightRef = FirestorePaths.weights(db, uid).document(today.iso)
        batch.setData(
            [
                "kg": currentWeightKg,
                "updatedAt": FieldValue.serverTimestamp()
            ],
            forDocument: weightRef
        )

        Self.logger
            .info(
                "[Profile] commitOnboarding.batch.commit start: uid=\(uid, privacy: .private) day=\(today.iso, privacy: .public)"
            )
        do {
            try await batch.commit()
            Self.logger.notice("[Profile] commitOnboarding.batch.commit success: uid=\(uid, privacy: .private)")
        } catch let error as NSError {
            Self.logger
                .error(
                    "[Profile] commitOnboarding.batch.commit failed: domain=\(error.domain, privacy: .public) code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw CommitError.networkFailure(error)
        }
    }

    func updateDailyTarget(
        uid: String,
        dailyKcal: Int,
        macrosG: MacroTargetsG,
        macroSplit: MacroSplit
    ) async throws {
        let profileRef = FirestorePaths.privateProfile(db, uid)
        let data: [String: Any] = [
            "manualDailyKcal": dailyKcal,
            "manualMacrosG": ["p": macrosG.protein, "f": macrosG.fat, "c": macrosG.carbs],
            "macroSplit": ["p": macroSplit.protein, "f": macroSplit.fat, "c": macroSplit.carbs],
            "updatedAt": FieldValue.serverTimestamp()
        ]
        Self.logger
            .info(
                "[Profile] updateDailyTarget start: uid=\(uid, privacy: .private) kcal=\(dailyKcal, privacy: .public) p=\(macrosG.protein, privacy: .public) f=\(macrosG.fat, privacy: .public) c=\(macrosG.carbs, privacy: .public)"
            )
        do {
            try await profileRef.setData(data, merge: true)
            Self.logger.notice("[Profile] updateDailyTarget success: uid=\(uid, privacy: .private)")
        } catch let error as NSError {
            Self.logger
                .error(
                    "[Profile] updateDailyTarget failed: domain=\(error.domain, privacy: .public) code=\(error.code, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw CommitError.networkFailure(error)
        }
    }

    func purgeUserData(uid: String) async throws {
        Self.logger.info("[Profile] purgeUserData start uid=\(uid, privacy: .private)")
        let userRef = FirestorePaths.userDoc(db, uid)

        let subcollections = ["private", "weights", "diary", "foods", "dishes", "ingredients"]
        for name in subcollections {
            try await deleteAllDocs(in: userRef.collection(name), label: name, uid: uid)
        }

        await SharedRecipeRepository().deleteOwned(uid: uid)

        try await userRef.delete()
        Self.logger.notice("[Profile] purgeUserData users/{uid} deleted uid=\(uid, privacy: .private)")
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

    func observeUserReadiness(uid: String) -> AsyncStream<ReadinessSnapshot> {
        observeDocumentReadiness(FirestorePaths.userDoc(db, uid), label: "user", uid: uid)
    }

    func observePrivateProfileReadiness(uid: String) -> AsyncStream<ReadinessSnapshot> {
        observeDocumentReadiness(FirestorePaths.privateProfile(db, uid), label: "privateProfile", uid: uid)
    }

    private func observeDocumentReadiness(
        _ ref: DocumentReference,
        label: String,
        uid: String
    ) -> AsyncStream<ReadinessSnapshot> {
        AsyncStream { continuation in
            Self.logger.info("[Profile] readiness.attach source=\(label, privacy: .public) uid=\(uid, privacy: .private)")
            let registration = ref.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let error {
                    Self.logger
                        .error(
                            "[Profile] readiness.error source=\(label, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                        )
                    continuation.yield(ReadinessSnapshot(isFromCache: false, isEmpty: true))
                    return
                }
                let isFromCache = snapshot?.metadata.isFromCache ?? true
                let isEmpty = !(snapshot?.exists ?? false)
                Self.logger
                    .debug(
                        "[Profile] readiness.fire source=\(label, privacy: .public) cached=\(isFromCache, privacy: .public) empty=\(isEmpty, privacy: .public)"
                    )
                continuation.yield(ReadinessSnapshot(isFromCache: isFromCache, isEmpty: isEmpty))
            }
            continuation.onTermination = { _ in
                Self.logger.info("[Profile] readiness.detach source=\(label, privacy: .public) uid=\(uid, privacy: .private)")
                registration.remove()
            }
        }
    }

    func observeUser(uid: String) -> AsyncStream<AppUser?> {
        let ref = FirestorePaths.userDoc(db, uid)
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
