import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class ProductCorrectionTests: LocalStoreTestCase {

    private let wrong = CachedMacros(kcal: 100, p: 10, f: 2, c: 8)
    private let corrected = CachedMacros(kcal: 150, p: 12, f: 5, c: 14)
    private let loggedWithWrong = CachedMacros(kcal: 200, p: 20, f: 4, c: 16)

    private func seed(in data: LocalData) async throws -> String {
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Cottage cheese", brand: "Farm", per100g: wrong, defaultServingG: nil),
            uid: uid
        )
        try await foods.commitCart(
            items: [.library(id, grams: 200, logged: loggedWithWrong, day: "2026-12-20")],
            uid: uid
        )
        return id
    }

    private func assertMacros(
        _ actual: CachedMacros?,
        _ expected: CachedMacros,
        _ message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let actual = try XCTUnwrap(actual, message, file: file, line: line)
        XCTAssertEqual(actual.kcal, expected.kcal, accuracy: 0.001, message, file: file, line: line)
        XCTAssertEqual(actual.p, expected.p, accuracy: 0.001, message, file: file, line: line)
        XCTAssertEqual(actual.f, expected.f, accuracy: 0.001, message, file: file, line: line)
        XCTAssertEqual(actual.c, expected.c, accuracy: 0.001, message, file: file, line: line)
    }

    func test_correctionWithThePastEntries_reachesEveryDay_andOnlyThisProduct() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let foods = FoodRepository(data: data)
        let other = try await foods.saveCustomFood(.makeMock(name: "Rye bread"), uid: uid)
        let bread = CachedMacros(kcal: 100, p: 4, f: 2, c: 16)
        try await foods.commitCart(items: [
            .library(id, grams: 50, logged: CachedMacros(kcal: 50, p: 5, f: 1, c: 4), meal: .dinner, day: "2026-11-02"),
            .library(other, grams: 40, logged: bread, meal: .dinner, day: "2026-11-02")
        ], uid: uid)

        let correction = ProductEdit(name: "Cottage cheese", brand: "Farm", isLiquid: false, per100g: corrected, defaultServingG: nil)
        try await foods.updateProduct(foodIdPath: id, to: correction, updatesPastEntries: true, uid: uid)

        let november = try await entries(on: "2026-11-02", in: data)
        try assertMacros(november.first { $0.foodId == id }?.cachedMacros, CachedMacros(kcal: 75, p: 6, f: 2.5, c: 7),
                         "Every past entry of the product is recomputed: 50 g of 150 kcal/100 g is 75 kcal.")
        try assertMacros(november.first { $0.foodId == other }?.cachedMacros, bread,
                         "Entries of other products keep their numbers.")
    }
}
