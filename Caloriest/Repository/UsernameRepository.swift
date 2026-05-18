import Foundation
import FirebaseFirestore

enum UsernameError: Error, Equatable, Sendable {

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
            return true
        case (.underlying(let a), .underlying(let b)):
            return a.domain == b.domain && a.code == b.code
        default:
            return false
        }
    }
}

struct UsernameRepository {
    let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func isTaken(_ username: String) async throws -> Bool {
        let snap = try await db.collection("usernames").document(username).getDocument()
        return snap.exists
    }

    func addClaimOperations(
        to batch: WriteBatch,
        username: String,
        uid: String,
        displayName: String?
    ) throws {
        guard UsernameValidator.isWellFormed(username) else {
            throw UsernameError.invalidFormat
        }
        guard !ReservedUsernames.contains(username) else {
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
    }
}
