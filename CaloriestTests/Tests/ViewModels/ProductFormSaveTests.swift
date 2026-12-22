@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class ProductFormSaveTests: OfflineFirestoreTestCase {

    private func makeForm(_ prefill: ProductPrefill = ProductPrefill(name: "Granola")) -> ProductFormViewModel {
        let form = ProductFormViewModel(prefill: prefill, foodRepository: FoodRepository(db: db))
        form.details.brand = " Home "
        form.numbers.kcal = "420.5"
        form.numbers.protein = "10"
        return form
    }

    private func products() async throws -> [QueryDocumentSnapshot] {
        try await cachedDocuments(FirestorePaths.foods(db, uid))
    }

    func test_confirmedProduct_isInTheLibrary_beforeTheMealIsAdded() async throws {
        let item = await makeForm().save(uid: uid)

        let saved = try await products()
        XCTAssertNotNil(item)
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved.first?.data()["name"] as? String, "Granola")
        XCTAssertEqual(saved.first?.data()["brand"] as? String, "Home")
        XCTAssertEqual(saved.first?.data()["source"] as? String, "userCreated")
        XCTAssertEqual((saved.first?.data()["per100g"] as? [String: Double])?["kcal"], 420.5)
    }

    func test_addingTheMeal_logsTheSavedProduct_andDoesNotCreateItAgain() async throws {
        let form = makeForm()
        let created = await form.save(uid: uid)
        let item = try XCTUnwrap(created).cartItem

        let cart = CartCommitViewModel(
            items: [item],
            meal: .lunch,
            day: CalendarDay(year: 2026, month: 5, day: 27),
            foodRepository: FoodRepository(db: db)
        )
        let logged = await cart.commit(uid: uid)

        let saved = try await products()
        let entries = try await cachedDocuments(FirestorePaths.diary(db, uid))
        XCTAssertTrue(logged)
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(entries.first?.data()["foodId"] as? String, saved.first.map { "foods/\($0.documentID)" })
    }

    func test_secondTap_doesNotSaveTheProductTwice() async throws {
        let form = makeForm()
        _ = await form.save(uid: uid)
        let second = await form.save(uid: uid)

        let saved = try await products()
        XCTAssertNil(second)
        XCTAssertEqual(saved.count, 1)
    }

    func test_leavingTheForm_asksOnlyWhenSomethingWasTyped() async {
        let form = ProductFormViewModel(prefill: ProductPrefill(name: "Granola"), foodRepository: MockFoodRepository())
        XCTAssertFalse(form.hasUnsavedWork, "The name came from the search field")
        form.numbers.kcal = "420"
        XCTAssertTrue(form.hasUnsavedWork)
        form.numbers.kcal = ""
        XCTAssertFalse(form.hasUnsavedWork)
        form.details.isLiquid = true
        XCTAssertTrue(form.hasUnsavedWork)
        form.numbers.kcal = "420"
        _ = await form.save(uid: uid)
        XCTAssertFalse(form.hasUnsavedWork, "A saved product cannot be lost")
    }

    func test_refusedSave_keepsWhatWasTyped() async {
        let repository = MockFoodRepository()
        repository.saveCustomFoodError = CocoaError(.coderInvalidValue)
        let form = ProductFormViewModel(prefill: ProductPrefill(), foodRepository: repository)
        form.details.name = "Granola"
        form.numbers.kcal = "420"
        let item = await form.save(uid: uid)
        XCTAssertNil(item)
        XCTAssertTrue(form.saveFailed)
        XCTAssertTrue(form.hasUnsavedWork)
    }

    func test_barcodeOfTheFailedScan_staysWithTheProduct() async throws {
        let form = makeForm(ProductPrefill(name: "Granola", barcode: "04820000000048"))
        _ = await form.save(uid: uid)

        let found = try await FoodRepository(db: db).findByBarcode("04820000000048", uid: uid)
        XCTAssertEqual(found?.name, "Granola")
    }
}
