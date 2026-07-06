import CaloriestShared
import XCTest
@testable import Caloriest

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

    func test_selectedFood_provenance_remoteCase_distinguishedBySlug() {
        let foodX = SelectedFood.makeMockRemote(slug: "slug-alpha", barcode: "1234567890123")
        let foodY = SelectedFood.makeMockRemote(slug: "slug-beta", barcode: "9876543210987")
        XCTAssertNotEqual(foodX, foodY,
                          "CLAUDE.md §7.2: remote provenance must be distinguished by slug — different slugs must not be equal")
        var seen = Set<SelectedFood>()
        seen.insert(foodX)
        seen.insert(foodY)
        XCTAssertEqual(seen.count, 2,
                       "SelectedFood with different slugs must hash to distinct buckets")
    }

    func test_selectedFood_provenance_remote_barcodeNil_isAllowed_perSchema7_2() {
        let food = SelectedFood.makeMockRemote(slug: "no-barcode-slug", barcode: nil)
        if case let .remote(slug, barcode, _) = food.provenance {
            XCTAssertEqual(slug, "no-barcode-slug",
                           "CLAUDE.md §7.2: remote provenance slug must match the initialised value")
            XCTAssertNil(barcode,
                         "CLAUDE.md §7.2: remote(slug:barcode:source:) allows nil barcode — " +
                             "a search hit may have no barcode. " +
                             "Catches a non-nil default being inserted on decode.")
        } else {
            XCTFail("Expected .remote provenance, got \(food.provenance)")
        }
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
        let remote = SelectedFood.makeMockRemote(slug: "shared-id")
        XCTAssertNotEqual(ownLibrary, remote,
                          "CLAUDE.md §7.2: ownLibrary and remote provenance cases are always distinct even if the id/slug strings match")
    }

    func test_selectedFood_imageURL_differs_makesValuesUnequal_perImageWiringSpec() {
        let withImage = SelectedFood.makeMockOwnLibrary(foodId: "img-food", imageURL: "https://example.com/a.jpg")
        let withoutImage = SelectedFood.makeMockOwnLibrary(foodId: "img-food", imageURL: nil)
        XCTAssertNotEqual(
            withImage, withoutImage,
            "Task spec (image wiring): SelectedFood.imageURL is a real stored field participating in the " +
                "synthesized Hashable/Equatable conformance — two values differing only by imageURL must not be " +
                "equal. Catches: imageURL declared but silently excluded from equality (e.g. via a manual == that " +
                "forgot it)."
        )
    }

    func test_selectedFood_isNotCodable_perProductionDeclaration() {
        XCTAssertFalse(
            SelectedFood.self is any Encodable.Type,
            "CLAUDE.md §7.2: SelectedFood is nonisolated struct with Hashable only (not Codable). " +
                "Provenance uses value-type cases with no payload requiring serialisation. " +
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

    func test_selectedFood_provenance_remote_sameSlugSameBarcode_hashesEqual() {
        let foodA = SelectedFood.makeMockRemote(slug: "duplicate-slug", barcode: "0000000000000")
        let foodB = SelectedFood.makeMockRemote(slug: "duplicate-slug", barcode: "0000000000000")
        XCTAssertEqual(foodA, foodB,
                       "CLAUDE.md §7.2: two .remote SelectedFood values with the same slug and barcode must be equal")
        var seen = Set<SelectedFood>()
        seen.insert(foodA)
        seen.insert(foodB)
        XCTAssertEqual(seen.count, 1,
                       "Identical .remote SelectedFood values must deduplicate in a Set")
    }
}
