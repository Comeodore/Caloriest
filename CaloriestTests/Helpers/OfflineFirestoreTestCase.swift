import FirebaseCore
@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
class OfflineFirestoreTestCase: BaseTestCase {

    let uid = "offline-user"
    let macros = CachedMacros(kcal: 100, p: 5, f: 2, c: 10)
    private var offlineFirestore: Firestore?

    var db: Firestore {
        guard let offlineFirestore else { fatalError("db accessed before setUp ran") }
        return offlineFirestore
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    override func setUp() async throws {
        try await super.setUp()
        offlineFirestore = try await makeFirestore()
    }

    func makeFirestore() async throws -> Firestore {
        try Self.makeOfflineFirestore()
    }

    override func tearDown() async throws {
        if let offlineFirestore {
            let app = offlineFirestore.app
            try await finishLateAnswers(of: offlineFirestore)
            try await offlineFirestore.terminate()
            _ = await app.delete()
        }
        offlineFirestore = nil
        try await super.tearDown()
    }

    private func finishLateAnswers(of db: Firestore) async throws {
        try await db.disableNetwork()
        for _ in 0..<3 {
            _ = try? await db.document("late/answers").getDocument(source: .cache)
        }
    }

    static func makeOfflineFirestore(host: String = "127.0.0.1:9") throws -> Firestore {
        let name = "offline-\(UUID().uuidString)"
        let options = FirebaseOptions(googleAppID: "1:1234567890:ios:0123456789abcdef", gcmSenderID: "1234567890")
        options.projectID = "demo-offline"
        options.apiKey = "AIzaSyDEMODEMODEMODEMODEMODEMODEMODEMO0"
        FirebaseApp.configure(name: name, options: options)
        let app = try XCTUnwrap(FirebaseApp.app(name: name))
        let db = Firestore.firestore(app: app)
        let settings = FirestoreSettings()
        settings.host = host
        settings.isSSLEnabled = false
        settings.cacheSettings = MemoryCacheSettings()
        db.settings = settings
        return db
    }

    func assertFinishesOffline(
        _ what: String,
        within timeout: TimeInterval = 2,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ operation: @escaping @MainActor () async throws -> Void
    ) async {
        let finished = XCTestExpectation(description: what)
        let task = Task { @MainActor in
            do {
                try await operation()
                finished.fulfill()
            } catch {
                XCTFail("\(what) failed offline: \(error)", file: file, line: line)
            }
        }
        let result = await XCTWaiter.fulfillment(of: [finished], timeout: timeout)
        task.cancel()
        XCTAssertEqual(result, .completed, "\(what) must be finished once the local cache has it", file: file, line: line)
    }

    func seedEntry(id: String, foodId: String? = nil, updatedAt: Any = FieldValue.serverTimestamp()) {
        FirestorePaths.diary(db, uid).document(id).setData([
            "day": "2026-05-27", "meal": "lunch", "foodId": foodId as Any, "grams": 100,
            "cachedMacros": macros.firestoreMap, "name": "Oats",
            "createdAt": FieldValue.serverTimestamp(), "updatedAt": updatedAt
        ])
    }

    func seedFood(id: String, barcode: String? = nil, slug: String? = nil) {
        var data: [String: Any] = [
            "name": "Oats", "per100g": macros.firestoreMap, "source": "zakaz",
            "createdAt": FieldValue.serverTimestamp(), "updatedAt": FieldValue.serverTimestamp()
        ]
        data["barcode"] = barcode
        data["slug"] = slug
        FirestorePaths.foods(db, uid).document(id).setData(data)
    }

    func cartItem(_ kind: CartCommitItem.Kind) -> CartCommitItem {
        CartCommitItem(
            kind: kind, meal: .lunch, day: "2026-05-27", grams: 80, cachedMacros: macros,
            per100g: macros, name: "Oats", isLiquid: false
        )
    }

    func cachedData(_ reference: DocumentReference) async -> [String: Any]? {
        try? await reference.getDocument(source: .cache).data()
    }

    func cachedDocuments(_ query: Query) async throws -> [QueryDocumentSnapshot] {
        try await query.getDocuments(source: .cache).documents
    }
}
