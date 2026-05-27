@testable import Caloriest
import CaloriestShared
import XCTest

@MainActor
final class SelectedFoodCodableTests: BaseTestCase {

    func test_selectedFood_provenance_ownLibraryCase_hashable_distinguishedByFoodId() {
        let foodA = SelectedFood.makeMockOwnLibrary(foodId: "food-001")
        let foodB = SelectedFood.makeMockOwnLibrary(foodId: "food-002")
        XCTAssertNotEqual(foodA, foodB,
            "CLAUDE.md §7.2: ownLibrary provenance must be distinguished by foodId — different IDs must not be equal")
        var seen = Set<SelectedFood>()
        seen.insert(foodA)
        seen.insert(foodB)
        XCTAssertEqual(seen.count, 2,
            "SelectedFood with different foodIds must hash to distinct buckets")
    }

    func test_selectedFood_provenance_openFoodFactsCase_distinguishedByBarcode() {
        let foodX = SelectedFood.makeMockOFF(barcode: "1234567890123")
        let foodY = SelectedFood.makeMockOFF(barcode: "9876543210987")
        XCTAssertNotEqual(foodX, foodY,
            "CLAUDE.md §7.2: openFoodFacts provenance must be distinguished by barcode — different barcodes must not be equal")
        var seen = Set<SelectedFood>()
        seen.insert(foodX)
        seen.insert(foodY)
        XCTAssertEqual(seen.count, 2,
            "SelectedFood with different barcodes must hash to distinct buckets")
    }

    func test_selectedFood_equality_sameProvenanceAndFields_isEqual() {
        let foodA = SelectedFood.makeMockOwnLibrary(
            foodId: "food-999",
            name: "Avocado",
            brand: "Fresh",
            per100g: CachedMacros(kcal: 160, p: 2, f: 15, c: 9),
            defaultServingG: 100
        )
        let foodB = SelectedFood.makeMockOwnLibrary(
            foodId: "food-999",
            name: "Avocado",
            brand: "Fresh",
            per100g: CachedMacros(kcal: 160, p: 2, f: 15, c: 9),
            defaultServingG: 100
        )
        XCTAssertEqual(foodA, foodB,
            "CLAUDE.md §7.2: two SelectedFood values with identical provenance and all fields must be equal")
    }

    func test_selectedFood_provenanceKinds_areNotEqual_perSchema7_2() {
        let ownLibrary = SelectedFood.makeMockOwnLibrary(foodId: "shared-id")
        let offFood = SelectedFood.makeMockOFF(barcode: "shared-id")
        XCTAssertNotEqual(ownLibrary, offFood,
            "CLAUDE.md §7.2: ownLibrary and openFoodFacts provenance cases are always distinct even if the id/barcode strings match")
    }

    func test_selectedFood_isNotCodable_perProductionDeclaration() {
        XCTAssertFalse(
            SelectedFood.self is any Encodable.Type,
            "SelectedFood is nonisolated struct with Hashable only (not Codable). " +
            "Provenance carries OFFProduct payload which is Codable, but SelectedFood itself does not conform. " +
            "This test documents the production declaration and prevents silent Codable adoption without a spec update."
        )
    }

    func test_selectedFood_provenance_ownLibrary_setDeduplication() {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "dup-food")
        var seen = Set<SelectedFood>()
        seen.insert(food)
        seen.insert(food)
        XCTAssertEqual(seen.count, 1,
            "Identical SelectedFood inserted twice must yield a set of exactly 1 element")
    }
}
