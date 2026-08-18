@preconcurrency import FirebaseFirestore
import Foundation

nonisolated extension Query {

    func firstDoc<T: Decodable>(as type: T.Type) async throws -> T? {
        let snapshot = try await limit(to: 1).getDocuments()
        guard let document = snapshot.documents.first else { return nil }
        return try document.data(as: type)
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
