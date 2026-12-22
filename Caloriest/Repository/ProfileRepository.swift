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

    func resetDailyTarget(uid: String) async throws

    func updatePlan(uid: String, plan: UserPlan, resetsDailyTarget: Bool)
}

nonisolated enum UserAnswer: Equatable {
    case found(AppUser)
    case missing
    case unreadable
}

struct ProfileRepository: ProfileRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositoryProfile)

    nonisolated(unsafe) let db: Firestore
    let outbox: WriteOutbox

    nonisolated init(db: Firestore = Firestore.firestore(), outbox: WriteOutbox = .live) {
        self.db = db
        self.outbox = outbox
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

        batch.commit(completion: outbox.receipt(.profile, "commitOnboarding"))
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
        profileRef.setData(data, merge: true, completion: outbox.receipt(.dailyTarget, "updateDailyTarget"))
    }

    func resetDailyTarget(uid: String) async throws {
        FirestorePaths.privateProfile(db, uid).setData(
            calculatedTargetFields.merging(["updatedAt": FieldValue.serverTimestamp()]) { $1 },
            merge: true,
            completion: outbox.receipt(.dailyTarget, "resetDailyTarget")
        )
    }

    func updatePlan(uid: String, plan: UserPlan, resetsDailyTarget: Bool) {
        var data = plan.firestoreMap
        data["updatedAt"] = FieldValue.serverTimestamp()
        if resetsDailyTarget {
            data.merge(calculatedTargetFields) { $1 }
        }
        FirestorePaths.privateProfile(db, uid).setData(
            data,
            merge: true,
            completion: outbox.receipt(.plan, "updatePlan")
        )
    }

    func recordTarget(uid: String, change: TargetHistory.Change) {
        FirestorePaths.privateProfile(db, uid).updateData(
            [FieldPath(["targetHistory", change.firstDay.iso]): change.target.firestoreMap]
        ) { error in
            guard let error else { return }
            Self.logger.error("[Profile] recordTarget failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private var calculatedTargetFields: [String: Any] {
        let split = MacroSplit.default
        return [
            "manualDailyKcal": FieldValue.delete(),
            "manualMacrosG": FieldValue.delete(),
            "macroSplit": ["p": split.protein, "f": split.fat, "c": split.carbs]
        ]
    }

    func observeUser(uid: String) -> AsyncStream<UserAnswer> {
        #if DEBUG
        if let simulated = DemoMode.profileAnswer { return simulated }
        #endif
        return AsyncStream { continuation in
            let user = FirestorePaths.userDoc(db, uid)
            let registration = user.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let answer = Self.answer(snapshot, error) {
                    continuation.yield(answer)
                }
            }
            continuation.onTermination = { _ in
                registration.remove()
            }
        }
    }

    func reconnect() async {
        #if DEBUG
        if DemoMode.isActive { return }
        #endif
        try? await db.disableNetwork()
        try? await db.enableNetwork()
    }

    private static func answer(_ snapshot: DocumentSnapshot?, _ error: Error?) -> UserAnswer? {
        guard let snapshot else {
            logger.error("[Profile] observeUser refused msg=\(error?.localizedDescription ?? "none", privacy: .public)")
            return .unreadable
        }
        guard snapshot.exists else {
            return isFromServer(snapshot) ? .missing : nil
        }
        return [snapshot].readable(as: AppUser.self).first.map(UserAnswer.found) ?? .unreadable
    }

    private static func isFromServer(_ snapshot: DocumentSnapshot) -> Bool {
        #if DEBUG
        if DemoMode.isActive { return true }
        #endif
        return !snapshot.metadata.isFromCache
    }
}
