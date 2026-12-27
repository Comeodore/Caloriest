import XCTest
@testable import Caloriest

@MainActor
final class ProxyMacrosCompleteTests: BaseTestCase {

    func test_complete_allFourFieldsPresentIncludingZeros_returnsNonNil_withExactValues() throws {
        let macros = ProxyMacros(kcal: 41, protein: 0, fat: 0, carbs: 10.1)

        let complete = try XCTUnwrap(
            macros.complete,
            "Honest numbers: zeros are legitimate values, not missing data — a macro set with all four fields " +
                "present (even when protein/fat equal 0) must map to a non-nil CachedMacros."
        )

        XCTAssertEqual(complete.kcal, 41, accuracy: 0.001, "kcal must map straight through, unrounded.")
        XCTAssertEqual(complete.p, 0, accuracy: 0.001,
                       "The genuine zero protein value must survive untouched, never mistaken for 'missing'.")
        XCTAssertEqual(complete.f, 0, accuracy: 0.001,
                       "The genuine zero fat value must survive untouched, never mistaken for 'missing'.")
        XCTAssertEqual(complete.c, 10.1, accuracy: 0.001,
                       "carbs must map straight through — catches a fat/carbs field swap.")
    }

    func test_complete_kcalNil_returnsNil() {
        let macros = ProxyMacros(kcal: nil, protein: 5, fat: 3, carbs: 20)
        XCTAssertNil(macros.complete,
                     "Unknown calories alone make the numbers incomplete; they never become 0 kcal.")
    }

    func test_complete_proteinNil_returnsNil() {
        let macros = ProxyMacros(kcal: 100, protein: nil, fat: 3, carbs: 20)
        XCTAssertNil(macros.complete,
                     "Unknown protein alone makes the numbers incomplete; it never becomes 0 g.")
    }
}
