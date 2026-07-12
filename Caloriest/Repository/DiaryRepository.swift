@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

protocol DiaryRepositoryProtocol {

    func addEntry(_ entry: DiaryEntry, uid: String) async throws
    func deleteEntry(id: String, uid: String) async throws
    func updateEntry(
        id: String,
        grams: Double,
        cachedMacros: CachedMacros,
        name: String,
        brand: String?,
        uid: String
    ) async throws
}

struct DiaryRepository: DiaryRepositoryProtocol {

    nonisolated static let logger: Logger = .caloriest(.repositoryDiary)

    nonisolated(unsafe) let db: Firestore

    nonisolated init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func entriesQuery(uid: String, day: CalendarDay) -> Query {
        FirestorePaths.diary(db, uid)
            .whereField("day", isEqualTo: day.iso)
            .order(by: "createdAt")
    }

    func recentsQuery(uid: String, limit: Int = 200) -> Query {
        FirestorePaths.diary(db, uid)
            .order(by: "updatedAt", descending: true)
            .limit(to: limit)
    }

    func observeTodayReadiness(uid: String, day: CalendarDay) -> AsyncStream<ReadinessSnapshot> {
        QueryReadiness.observe(entriesQuery(uid: uid, day: day), label: "Diary", logger: Self.logger)
    }

    func observeRecentsReadiness(uid: String) -> AsyncStream<ReadinessSnapshot> {
        QueryReadiness.observe(recentsQuery(uid: uid), label: "Diary", logger: Self.logger)
    }

    func observeEntries(uid: String, day: CalendarDay) -> AsyncStream<DiaryEntriesSnapshot> {
        let query = entriesQuery(uid: uid, day: day)
        return AsyncStream { continuation in
            let registration = query.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let error {
                    Self.logger
                        .error(
                            "[Diary] observeEntries.fire error uid=\(uid, privacy: .private) day=\(day.iso, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                        )
                    continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: false))
                    return
                }
                guard let snapshot else {
                    continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))
                    return
                }
                let isFromCache = snapshot.metadata.isFromCache
                let decoded = snapshot.documents.compactMap { try? $0.data(as: DiaryEntry.self) }
                continuation.yield(DiaryEntriesSnapshot(entries: decoded, isFromCache: isFromCache))
            }
            continuation.onTermination = { _ in
                registration.remove()
            }
        }
    }

    func addEntry(_ entry: DiaryEntry, uid: String) async throws {
        let ref = FirestorePaths.diary(db, uid).document()
        var copy = entry
        copy.id = ref.documentID
        do {
            try ref.setData(from: copy, merge: false)
            Self.logger.notice("[Diary] addEntry success: id=\(ref.documentID, privacy: .private)")
        } catch {
            Self.logger
                .error(
                    "[Diary] addEntry failed: id=\(ref.documentID, privacy: .private) msg=\(error.localizedDescription, privacy: .public)"
                )
            throw error
        }
    }

    func updateGrams(entryId: String, uid: String, grams: Double) async throws {
        do {
            try await FirestorePaths.diary(db, uid).document(entryId).updateData([
                "grams": grams,
                "updatedAt": FieldValue.serverTimestamp()
            ])
            Self.logger.notice("[Diary] updateGrams success: id=\(entryId, privacy: .private)")
        } catch {
            Self.logger
                .error("[Diary] updateGrams failed: id=\(entryId, privacy: .private) msg=\(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    func updateEntry(
        id: String,
        grams: Double,
        cachedMacros: CachedMacros,
        name: String,
        brand: String?,
        uid: String
    ) async throws {
        let trimmedBrand = brand?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasBrand = !(trimmedBrand?.isEmpty ?? true)
        let macrosMap: [String: Any] = [
            "kcal": cachedMacros.kcal,
            "p": cachedMacros.p,
            "f": cachedMacros.f,
            "c": cachedMacros.c
        ]
        var payload: [String: Any] = [
            "grams": grams,
            "cachedMacros": macrosMap,
            "name": name,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        payload["brand"] = hasBrand ? (trimmedBrand ?? "") : FieldValue.delete()
        do {
            try await FirestorePaths.diary(db, uid).document(id).updateData(payload)
            Self.logger.notice("[Diary] updateEntry success: id=\(id, privacy: .private)")
        } catch {
            Self.logger
                .error("[Diary] updateEntry failed: id=\(id, privacy: .private) msg=\(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    func deleteEntry(id: String, uid: String) async throws {
        do {
            try await FirestorePaths.diary(db, uid).document(id).delete()
            Self.logger.notice("[Diary] deleteEntry success: id=\(id, privacy: .private)")
        } catch {
            Self.logger.error("[Diary] deleteEntry failed: id=\(id, privacy: .private) msg=\(error.localizedDescription, privacy: .public)")
            throw error
        }
    }
}
