import XCTest
@testable import Caloriest

@MainActor
final class CachedMacrosScaleTests: BaseTestCase {

    func test_scaled_byOneAndAHalf_scalesCaloriesAndEveryMacro() {
        let macros = CachedMacros(kcal: 200, p: 10, f: 5, c: 20)
        let scaled = macros.scaled(by: 1.5)
        XCTAssertEqual(scaled.kcal, 300, accuracy: 0.0001,
                       "Hand-computed: 200 × 1.5 = 300 kcal. Catches: kcal not scaled, or scaled by another field's factor.")
        XCTAssertEqual(scaled.p, 15, accuracy: 0.0001,
                       "Hand-computed: 10 × 1.5 = 15 g protein. Catches: p swapped with another field (all four " +
                           "fixture values are distinct, so a swap changes the result).")
        XCTAssertEqual(scaled.f, 7.5, accuracy: 0.0001,
                       "Hand-computed: 5 × 1.5 = 7.5 g fat. Catches: f left unscaled (would read 5) or swapped with p/c.")
        XCTAssertEqual(scaled.c, 30, accuracy: 0.0001,
                       "Hand-computed: 20 × 1.5 = 30 g carbs. Catches: c left unscaled (would read 20) or swapped with kcal.")
    }
}
