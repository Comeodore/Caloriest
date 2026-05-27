@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

enum UsernameError: Error, Equatable {
    case taken
    case reserved
    case invalidFormat
    case permissionDenied
    case underlying(NSError)

    static func == (lhs: UsernameError, rhs: UsernameError) -> Bool {
        switch (lhs, rhs) {
        case (.taken, .taken),
             (.reserved, .reserved),
             (.invalidFormat, .invalidFormat),
             (.permissionDenied, .permissionDenied):
            true
        case let (.underlying(a), .underlying(b)):
            a.domain == b.domain && a.code == b.code
        default:
            false
        }
    }
}

protocol UsernameRepositoryProtocol {

    func isTaken(_ username: String) async throws -> Bool
}

struct UsernameRepository: UsernameRepositoryProtocol {

    nonisolated static let logger = Logger(subsystem: "com.caloriest.app", category: "Repository.Username")

    nonisolated(unsafe) let db: Firestore

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func isTaken(_ username: String) async throws -> Bool {
        Self.logger.info("[Username] isTaken start: username=\(username, privacy: .private)")
        do {
            let snap = try await db.collection("usernames").document(username).getDocument()
            Self.logger
                .notice(
                    "[Username] isTaken success: username=\(username, privacy: .private) taken=\(snap.exists, privacy: .public) cached=\(snap.metadata.isFromCache, privacy: .public)"
                )
            return snap.exists
        } catch {
            Self.logger
                .error(
                    "[Username] isTaken failed: username=\(username, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func addClaimOperations(
        to batch: WriteBatch,
        username: String,
        uid: String,
        displayName: String?
    ) throws {
        Self.logger.info("[Username] addClaimOperations start: uid=\(uid, privacy: .private) username=\(username, privacy: .private)")
        guard UsernameValidator.isWellFormed(username) else {
            Self.logger.error("[Username] addClaimOperations rejected: reason=invalidFormat username=\(username, privacy: .private)")
            throw UsernameError.invalidFormat
        }
        guard !ReservedUsernames.contains(username) else {
            Self.logger.error("[Username] addClaimOperations rejected: reason=reserved username=\(username, privacy: .private)")
            throw UsernameError.reserved
        }

        let usernameRef = db.collection("usernames").document(username)
        let userRef = db.collection("users").document(uid)

        batch.setData(
            [
                "uid": uid,
                "createdAt": FieldValue.serverTimestamp()
            ],
            forDocument: usernameRef
        )

        var userData: [String: Any] = [
            "username": username,
            "shareLibrary": false,
            "profileComplete": true,
            "createdAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if let displayName, !displayName.isEmpty {
            userData["displayName"] = displayName
        }
        batch.setData(userData, forDocument: userRef)
        Self.logger
            .notice(
                "[Username] addClaimOperations appended: uid=\(uid, privacy: .private) username=\(username, privacy: .private) hasDisplayName=\(displayName?.isEmpty == false, privacy: .public)"
            )
    }
}
