@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class UnreadableDocumentTests: OfflineFirestoreTestCase {

    func test_unreadableProduct_doesNotBlockLogging() async throws {
        FirestorePaths.foods(db, uid).document("broken").setData([
            "name": "Oats", "per100g": "not a number", "source": "zakaz", "slug": "oats-1"
        ], completion: nil)
        try await FoodRepository(db: db).commitCart(
            items: [cartItem(.remoteFood(slug: "oats-1", barcode: nil, source: .zakaz))], uid: uid
        )
        let entries = try await cachedDocuments(FirestorePaths.diary(db, uid))
        XCTAssertEqual(entries.count, 1)
        XCTAssertNotEqual(entries.first?.data()["foodId"] as? String, "foods/broken")
    }
}
