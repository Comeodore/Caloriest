@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class ProductCorrectionTests: OfflineFirestoreTestCase {

    private let used = Timestamp(seconds: 1_700_000_000, nanoseconds: 0)
    private let corrected = ProductEdit(
        name: "Oat milk",
        brand: "Oatly",
        isLiquid: true,
        per100g: CachedMacros(kcal: 60, p: 1, f: 3, c: 6.6),
        defaultServingG: 250
    )

    private func correct(_ edit: ProductEdit, updatesPastEntries: Bool) async throws {
        try await FoodRepository(db: db).updateProduct(
            foodIdPath: "foods/f1", to: edit, updatesPastEntries: updatesPastEntries, uid: uid
        )
    }

    private func entry(_ id: String) async throws -> DiaryEntry {
        try await FirestorePaths.diary(db, uid).document(id).getDocument(source: .cache).data(as: DiaryEntry.self)
    }

    private func seed() {
        seedFood(id: "f1", barcode: "04820000000017")
        seedEntry(id: "e1", foodId: "foods/f1", updatedAt: used)
        FirestorePaths.diary(db, uid).document("e1").updateData(["grams": 200])
        seedEntry(id: "other", foodId: "foods/f2", updatedAt: used)
    }

    func test_correction_isSavedOffline_andReadableByInstalledVersions() async throws {
        seed()
        await assertFinishesOffline("product correction") {
            try await self.correct(self.corrected, updatesPastEntries: false)
        }
        let food = try await FirestorePaths.foods(db, uid).document("f1").getDocument(source: .cache).data(as: Food.self)
        XCTAssertTrue(corrected.isCarried(by: food))
        XCTAssertEqual(food.defaultServingG, 250)
        XCTAssertEqual(food.barcode, "04820000000017")
        XCTAssertEqual(food.source, .zakaz)
    }

    func test_pastEntries_keepTheirValues_byDefault() async throws {
        seed()
        try await correct(corrected, updatesPastEntries: false)
        let past = try await entry("e1")
        XCTAssertEqual(past.cachedMacros, macros)
        XCTAssertNil(past.isLiquid)
        XCTAssertEqual(past.name, "Oat milk", "A new name reaches past entries as before")
        XCTAssertEqual(past.brand, "Oatly")
    }

    func test_pastEntries_areRecalculatedWhenAsked() async throws {
        seed()
        try await correct(corrected, updatesPastEntries: true)
        let past = try await entry("e1")
        XCTAssertEqual(past.cachedMacros.kcal, 120, accuracy: 0.001)
        XCTAssertEqual(past.cachedMacros.c, 13.2, accuracy: 0.001)
        XCTAssertEqual(past.isLiquid, true)
        XCTAssertEqual(past.grams, 200)
        XCTAssertEqual(past.updatedAt, used, "A correction is not a use")
        let other = try await entry("other")
        XCTAssertEqual(other.cachedMacros, macros)
        XCTAssertEqual(other.name, "Oats")
    }

    func test_secondCorrection_replacesTheFirst_inPastEntries() async throws {
        seed()
        var second = corrected
        second.per100g.kcal = 80
        try await correct(corrected, updatesPastEntries: true)
        try await correct(second, updatesPastEntries: true)
        _ = try await FirestorePaths.diary(db, uid).whereField("foodId", isEqualTo: "foods/f1").getDocuments()
        let past = try await entry("e1")
        XCTAssertEqual(past.cachedMacros.kcal, 160, accuracy: 0.001)
    }
}
