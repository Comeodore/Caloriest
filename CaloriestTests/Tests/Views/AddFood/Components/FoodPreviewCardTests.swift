import XCTest
@testable import Caloriest

@MainActor
final class FoodPreviewCardTests: BaseTestCase {

    func test_hitMacros_allThreeMacrosPresent_returnsCachedMacrosMatchingHitValues() throws {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 38.0,
            protein100: 3.2,
            fat100: 1.0,
            carbs100: 4.7
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros returns a non-nil CachedMacros when ALL THREE of " +
                "protein100/fat100/carbs100 are non-nil."
        )
        XCTAssertEqual(macros.kcal, 38.0, accuracy: 0.001,
                       "Task spec §2: CachedMacros.kcal must come from hit.kcal100 when present. " +
                           "Catches: kcal hardcoded to 0 or dropped even though kcal100 is present.")
        XCTAssertEqual(macros.p, 3.2, accuracy: 0.001,
                       "Task spec §2: CachedMacros.p must equal hit.protein100. Catches: p/f/c fields swapped.")
        XCTAssertEqual(macros.f, 1.0, accuracy: 0.001,
                       "Task spec §2: CachedMacros.f must equal hit.fat100. Catches: p/f/c fields swapped.")
        XCTAssertEqual(macros.c, 4.7, accuracy: 0.001,
                       "Task spec §2: CachedMacros.c must equal hit.carbs100. Catches: p/f/c fields swapped.")
    }

    func test_hitMacros_proteinNil_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 250,
            protein100: nil,
            fat100: 8,
            carbs100: 35
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros returns nil when ANY of the three macros is nil (honest numbers) — " +
                "protein100 nil here even though fat100/carbs100 are present. " +
                "Catches: a mutant that fabricates protein 0 via '?? 0' instead of refusing to build CachedMacros."
        )
    }

    func test_hitMacros_fatNil_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 250,
            protein100: 10,
            fat100: nil,
            carbs100: 35
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros returns nil when fat100 is nil, even though protein100/carbs100 are present. " +
                "Catches: a mutant that only guards protein100/carbs100 and lets a nil fat100 fabricate a zero."
        )
    }

    func test_hitMacros_carbsNil_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 250,
            protein100: 10,
            fat100: 8,
            carbs100: nil
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros returns nil when carbs100 is nil, even though protein100/fat100 are present. " +
                "Catches: a mutant that only guards protein100/fat100 and lets a nil carbs100 fabricate a zero."
        )
    }

    func test_hitMacros_allThreeNil_oldShapeHit_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 100,
            protein100: nil,
            fat100: nil,
            carbs100: nil
        )
        XCTAssertNil(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §1+§2: an old-shape /v1/search hit (no macro keys, all three nil) must yield a nil " +
                "CachedMacros so the preview card hides the macros row entirely rather than rendering fabricated " +
                "zeros — backward compatibility at the UI-mapping layer, not just the decode layer."
        )
    }

    func test_hitMacros_kcal100Nil_allMacrosPresent_returnsCachedMacrosWithKcalZero() throws {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: nil,
            protein100: 5.0,
            fat100: 2.0,
            carbs100: 20.0
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: hitMacros only requires protein100/fat100/carbs100 to be non-nil — a nil kcal100 must " +
                "NOT prevent CachedMacros from being built (kcal is displayed separately from the hit)."
        )
        XCTAssertEqual(
            macros.kcal, 0, accuracy: 0.001,
            "Task spec §2: 'kcal100 nil with all three macros present → CachedMacros with kcal 0' — the row only " +
                "shows P/F/C. Catches: force-unwrapping kcal100 (crash) or leaving a stale/default non-zero kcal."
        )
        XCTAssertEqual(macros.p, 5.0, accuracy: 0.001)
        XCTAssertEqual(macros.f, 2.0, accuracy: 0.001)
        XCTAssertEqual(macros.c, 20.0, accuracy: 0.001)
    }

    func test_hitMacros_zeroValueMacros_sodaExample_returnsNonNilWithExactZeros() throws {
        let hit = MockFoodSearchClient.makeHit(
            kcal100: 39,
            protein100: 0,
            fat100: 0,
            carbs100: 9.6
        )
        let macros = try XCTUnwrap(
            FoodPreviewCard.hitMacros(hit),
            "Task spec §2: 'Zero values are legitimate (e.g. soda: p 0, f 0, c 9.6) → non-nil CachedMacros with " +
                "those exact values.' A present-but-zero macro is NOT the same as an absent (nil) macro. " +
                "Catches: a truthiness check (e.g. 'guard let p = hit.protein100, p > 0') that mistakes a real " +
                "zero for missing data and wrongly returns nil."
        )
        XCTAssertEqual(macros.p, 0, accuracy: 0.001,
                       "Task spec §2: protein 0 must decode through as an honest zero, not trigger the nil branch.")
        XCTAssertEqual(macros.f, 0, accuracy: 0.001,
                       "Task spec §2: fat 0 must decode through as an honest zero, not trigger the nil branch.")
        XCTAssertEqual(macros.c, 9.6, accuracy: 0.001,
                       "Task spec §2: carbs 9.6 must pass through unchanged alongside the two legitimate zeros.")
    }
}
