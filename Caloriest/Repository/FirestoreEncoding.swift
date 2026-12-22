@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

nonisolated extension Firestore {

    var isClosed: Bool {
        Firestore.firestore(app: app) !== self
    }
}

nonisolated extension Query {

    func firstDoc<T: Decodable>(as type: T.Type) async throws -> T? {
        if let cached = await cachedDocuments().readable(as: type).first {
            return cached
        }
        return try await getDocuments().documents.readable(as: type).first
    }

    func cachedDocuments() async -> [QueryDocumentSnapshot] {
        await (try? getDocuments(source: .cache))?.documents ?? []
    }
}

nonisolated extension Sequence where Element: DocumentSnapshot {

    func readable<T: Decodable>(as type: T.Type) -> [T] {
        compactMap { document in
            do {
                return try document.data(as: type)
            } catch {
                Logger.caloriest(.repositoryReads)
                    .error(
                        "[Read] unreadable document skipped in \(document.reference.parent.collectionID, privacy: .public): \(String(describing: error), privacy: .private)"
                    )
                return nil
            }
        }
    }

    func logUnreadable(as type: (some Decodable).Type) {
        _ = readable(as: type)
    }
}

nonisolated extension DocumentReference {

    func cachedDocument() async -> DocumentSnapshot? {
        guard let snapshot = try? await getDocument(source: .cache), snapshot.exists else { return nil }
        return snapshot
    }

    func awaitLocalWrite() async {
        _ = await cachedDocument()
    }
}

nonisolated extension CachedMacros {

    var firestoreMap: [String: Any] {
        ["kcal": kcal, "p": p, "f": f, "c": c]
    }
}

nonisolated enum FirestoreEncoding {

    static func brandFieldValue(_ brand: String?) -> Any {
        guard let trimmed = brand?.trimmedNonEmpty else { return FieldValue.delete() }
        return trimmed
    }

    static func servingFieldValue(_ grams: Double?) -> Any {
        guard let grams else { return FieldValue.delete() }
        return grams
    }
}
