@preconcurrency import FirebaseFirestore
import Foundation
import OSLog

protocol DiaryRepositoryProtocol {

    func deleteEntry(id: String, uid: String) async throws
    func updateEntry(
        id: String,
        meal: Meal,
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
    let outbox: WriteOutbox

    nonisolated init(db: Firestore = Firestore.firestore(), outbox: WriteOutbox = .live) {
        self.db = db
        self.outbox = outbox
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

    func observeEntries(uid: String, day: CalendarDay) -> AsyncStream<DiaryEntriesSnapshot> {
        let answers = entriesQuery(uid: uid, day: day).snapshots()
        return AsyncStream { continuation in
            let task = Task {
                for await answer in answers {
                    switch answer {
                    case let .success(snapshot):
                        continuation.yield(DiaryEntriesSnapshot(
                            entries: snapshot.documents.readable(as: DiaryEntry.self),
                            isFromCache: snapshot.metadata.isFromCache
                        ))
                    case let .failure(error):
                        Self.logger
                            .error(
                                "[Diary] observeEntries.fire error uid=\(uid, privacy: .private) day=\(day.iso, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                            )
                        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: false))
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func observeLoggedDays(uid: String, from first: CalendarDay, through last: CalendarDay) -> AsyncStream<Set<CalendarDay>> {
        let query = FirestorePaths.diary(db, uid)
            .whereField("day", isGreaterThanOrEqualTo: first.iso)
            .whereField("day", isLessThanOrEqualTo: last.iso)
        return AsyncStream { continuation in
            let registration = query.addSnapshotListener { snapshot, error in
                if let error {
                    Self.logger.error("[Diary] observeLoggedDays failed msg=\(error.localizedDescription, privacy: .public)")
                }
                let days = snapshot?.documents.compactMap { ($0.get("day") as? String).flatMap(CalendarDay.init(iso:)) }
                continuation.yield(Set(days ?? []))
            }
            continuation.onTermination = { _ in
                registration.remove()
            }
        }
    }

    func updateEntry(
        id: String,
        meal: Meal,
        grams: Double,
        cachedMacros: CachedMacros,
        name: String,
        brand: String?,
        uid: String
    ) async throws {
        var payload: [String: Any] = [
            "meal": meal.rawValue,
            "grams": grams,
            "cachedMacros": cachedMacros.firestoreMap,
            "name": name,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        payload["brand"] = FirestoreEncoding.brandFieldValue(brand)
        FirestorePaths.diary(db, uid).document(id).updateData(payload, completion: outbox.receipt(.diary, "updateEntry"))
    }

    func deleteEntry(id: String, uid: String) async throws {
        let ref = FirestorePaths.diary(db, uid).document(id)
        ref.delete(completion: outbox.receipt(.diary, "deleteEntry"))
        await ref.awaitLocalWrite()
    }
}
