import XCTest
@testable import Caloriest

@MainActor
final class UnlikelyNumbersTests: BaseTestCase {

    private func doubt(_ kcal: Double, _ protein: Double, _ fat: Double, _ carbs: Double, liquid: Bool = false)
        -> FoodNumbersCheck.Doubt? {
        FoodNumbersCheck.doubt(per100g: CachedMacros(kcal: kcal, p: protein, f: fat, c: carbs), isLiquid: liquid)
    }

    func test_weight_outsideTheRange() {
        XCTAssertEqual(WeightCheck.of(725, previous: 72.4), .outOfRange)
        XCTAssertEqual(WeightCheck.of(29.9, previous: nil), .outOfRange)
        XCTAssertEqual(WeightCheck.of(30, previous: nil), .fine)
        XCTAssertEqual(WeightCheck.of(220, previous: nil), .fine)
    }

    func test_weight_farFromThePrevious() {
        XCTAssertEqual(WeightCheck.of(220, previous: 72.4), .unusual)
        XCTAssertEqual(WeightCheck.of(77.5, previous: 72.4), .unusual, "5.1 kg away")
        XCTAssertEqual(WeightCheck.of(77.4, previous: 72.4), .fine, "exactly 5 kg away")
        XCTAssertEqual(WeightCheck.of(48, previous: 84), .unusual, "swapped digits")
    }

    func test_healthyWeight_for180cm() {
        let range = HealthyWeight.rangeKg(heightCm: 180)
        XCTAssertEqual(range.lowerBound, 60.0, accuracy: 0.001, "18.5 × 1.8² = 59.94, rounded up to 0.1")
        XCTAssertEqual(range.upperBound, 80.6, accuracy: 0.001, "24.9 × 1.8² = 80.676, rounded down to 0.1")
        XCTAssertTrue(HealthyWeight.isBelow(kg: 59.9, heightCm: 180))
        XCTAssertFalse(HealthyWeight.isBelow(kg: 60, heightCm: 180))
    }

    func test_food_moreThanPureFat() {
        XCTAssertEqual(doubt(901, 0, 0, 0), .moreThanPureFat)
        XCTAssertNil(doubt(900, 0, 100, 0), "oil")
        XCTAssertNil(doubt(884, 0, 100, 0), "oil as printed on the bottle")
    }

    func test_food_macrosOverHundred() {
        XCTAssertEqual(doubt(500, 40, 31, 30), .macrosOverHundred(grams: 101))
        XCTAssertNil(doubt(400, 0, 0, 100), "sugar")
    }

    func test_food_caloriesFarFromTheMacros() {
        XCTAssertEqual(doubt(35, 10, 8, 60), .caloriesDisagree(expectedKcal: 352), "a digit is missing")
        XCTAssertEqual(doubt(700, 10, 1, 20), .caloriesDisagree(expectedKcal: 129), "far too many")
        XCTAssertEqual(doubt(420, 0.2, 0, 10.6, liquid: true), .caloriesDisagree(expectedKcal: 43), "42 with an extra 0")
    }

    func test_food_fibreAlcoholAndSkippedMacros_areFine() {
        XCTAssertNil(doubt(216, 15.6, 4.3, 64.5), "wheat bran: 42.8 g of the carbs are fibre")
        XCTAssertNil(doubt(34, 1.9, 0.5, 6.5), "raspberries, fibre not counted as carbs")
        XCTAssertNil(doubt(231, 0, 0, 0, liquid: true), "vodka")
        XCTAssertNil(doubt(85, 0.1, 0, 2.6, liquid: true), "wine: 10 g alcohol")
        XCTAssertNil(doubt(250, 20, 0, 0), "only protein entered")
        XCTAssertNil(doubt(539, 6.3, 30.9, 57.5), "chocolate spread")
        XCTAssertNil(doubt(0, 0, 0, 0), "water")
    }

    func test_typing_isNotWrongUntilItCannotBecomeRight() {
        let height = 120.0...220.0
        XCTAssertFalse(NumericEntry.isWrong(18, in: height, finished: false))
        XCTAssertTrue(NumericEntry.isWrong(18, in: height, finished: true))
        XCTAssertTrue(NumericEntry.isWrong(1800, in: height, finished: false))
        XCTAssertFalse(NumericEntry.isWrong(180, in: height, finished: true))
    }

    func test_targetWeight_directionAndHealthyRange() throws {
        let draft = OnboardingDraftViewModel()
        draft.heightCm = 180
        draft.currentKg = 84
        draft.goal = .lose
        draft.targetKg = 84
        XCTAssertEqual(try XCTUnwrap(draft.targetKg), 79, accuracy: 0.0001, "84 is not below 84: the default, 84 - 5")
        XCTAssertFalse(draft.targetIsBelowHealthy)
        draft.targetKg = 59.9
        XCTAssertEqual(try XCTUnwrap(draft.targetKg), 59.9, accuracy: 0.0001)
        XCTAssertTrue(draft.targetIsBelowHealthy)
        draft.targetKg = 78
        XCTAssertEqual(try XCTUnwrap(draft.targetKg), 78, accuracy: 0.0001)
        XCTAssertFalse(draft.targetIsBelowHealthy)
        draft.goal = .gain
        XCTAssertEqual(try XCTUnwrap(draft.targetKg), 87, accuracy: 0.0001, "78 is not above 84: the default, 84 + 3")
    }
}
