import XCTest
@testable import Caloriest

@MainActor
final class ProxyMacrosCompleteTests: BaseTestCase {

    func test_complete_allFourFieldsPresentIncludingZeros_returnsNonNil_withExactValues() throws {
        let macros = ProxyMacros(kcal: 41, protein: 0, fat: 0, carbs: 10.1)

        let complete = try XCTUnwrap(
            macros.complete,
            "CLAUDE.md honest-numbers rule: zeros are legitimate values, not missing data — a macro set with " +
                "all four fields present (even when protein/fat equal 0) must map to a non-nil CachedMacros. " +
                "Mutant: a completeness check using truthiness (`kcal != 0`) instead of nil-checks would wrongly " +
                "reject this."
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
                     "Spec: 'returns CachedMacros only when ALL FOUR fields are non-nil' — a nil kcal alone must " +
                         "fail completeness. Mutant: a guard that omits the kcal check would let this through with " +
                         "a fabricated 0 kcal.")
    }

    func test_complete_proteinNil_returnsNil() {
        let macros = ProxyMacros(kcal: 100, protein: nil, fat: 3, carbs: 20)
        XCTAssertNil(macros.complete,
                     "Spec: a nil protein alone must fail completeness. " +
                         "Mutant: a guard that omits the protein check would let this through with a fabricated 0g protein.")
    }

    func test_complete_fatNil_returnsNil() {
        let macros = ProxyMacros(kcal: 100, protein: 5, fat: nil, carbs: 20)
        XCTAssertNil(macros.complete,
                     "Spec: a nil fat alone must fail completeness. " +
                         "Mutant: a guard that omits the fat check would let this through with a fabricated 0g fat.")
    }

    func test_complete_carbsNil_returnsNil() {
        let macros = ProxyMacros(kcal: 100, protein: 5, fat: 3, carbs: nil)
        XCTAssertNil(macros.complete,
                     "Spec: a nil carbs alone must fail completeness. " +
                         "Mutant: a guard that omits the carbs check would let this through with a fabricated 0g carbs.")
    }

    func test_complete_allFourFieldsNil_returnsNil() {
        let macros = ProxyMacros(kcal: nil, protein: nil, fat: nil, carbs: nil)
        XCTAssertNil(macros.complete,
                     "Spec: the found:false / not-yet-resolved sentinel shape (all four nil) must map to nil, " +
                         "never a fabricated all-zero CachedMacros.")
    }
}
