@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class ProductMemoryTests: OfflineFirestoreTestCase {

    func test_firstLoggedAmount_doesNotBecomeThePortionOfTheProduct() async throws {
        try await FoodRepository(db: db).commitCart(
            items: [cartItem(.remoteFood(slug: "oats-1", barcode: nil, source: .zakaz)), cartItem(.remoteFood(slug: "oats-2", barcode: nil, source: .gemini))],
            uid: uid
        )
        let foods = try await cachedDocuments(FirestorePaths.foods(db, uid))
        XCTAssertEqual(foods.count, 2)
        for food in foods {
            XCTAssertNil(food.data()["defaultServingG"], "Nobody told the size of a portion")
        }
    }

    func test_productRename_keepsWhenEachEntryWasLastUsed() async throws {
        let older = Timestamp(seconds: 1_700_000_000, nanoseconds: 0)
        let newer = Timestamp(seconds: 1_700_000_900, nanoseconds: 0)
        seedFood(id: "f1")
        seedEntry(id: "older", foodId: "foods/f1", updatedAt: older)
        seedEntry(id: "newer", foodId: "foods/f1", updatedAt: newer)

        try await FoodRepository(db: db).applyIdentityEdit(foodIdPath: "foods/f1", name: "Porridge", brand: nil, uid: uid)

        let recents = try await cachedDocuments(DiaryRepository(db: db).recentsQuery(uid: uid))
        XCTAssertEqual(recents.map(\.documentID), ["newer", "older"])
        XCTAssertEqual(recents.map { $0.data()["name"] as? String }, ["Porridge", "Porridge"])
        XCTAssertEqual(recents.map { $0.data()["updatedAt"] as? Timestamp }, [newer, older])
    }

    func test_estimateWithoutASlug_isNotTakenForAnotherOne() async throws {
        let repository = FoodRepository(db: db)
        try await repository.commitCart(items: [cartItem(.remoteFood(slug: "", barcode: nil, source: .gemini))], uid: uid)
        try await repository.commitCart(items: [cartItem(.remoteFood(slug: "", barcode: nil, source: .gemini))], uid: uid)

        let foods = try await cachedDocuments(FirestorePaths.foods(db, uid))
        XCTAssertEqual(foods.count, 2)
    }
}
