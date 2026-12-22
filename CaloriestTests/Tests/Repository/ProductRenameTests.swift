@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class ProductRenameTests: OfflineFirestoreTestCase {

    func test_secondRename_isNotUndone_byTheLateAnswerToTheFirst() async throws {
        seedFood(id: "f1")
        seedEntry(id: "e1", foodId: "foods/f1")
        let repository = FoodRepository(db: db)

        try await repository.applyIdentityEdit(foodIdPath: "foods/f1", name: "First", brand: nil, uid: uid)
        try await repository.applyIdentityEdit(foodIdPath: "foods/f1", name: "Second", brand: nil, uid: uid)
        _ = try await FirestorePaths.diary(db, uid).whereField("foodId", isEqualTo: "foods/f1").getDocuments()

        let food = await cachedData(FirestorePaths.foods(db, uid).document("f1"))
        let entry = await cachedData(FirestorePaths.diary(db, uid).document("e1"))
        XCTAssertEqual(food?["name"] as? String, "Second")
        XCTAssertEqual(entry?["name"] as? String, "Second")
    }
}
