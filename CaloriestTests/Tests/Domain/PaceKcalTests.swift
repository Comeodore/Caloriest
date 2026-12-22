import XCTest
@testable import Caloriest

@MainActor
final class PaceKcalTests: BaseTestCase {

    func test_dailyTargetRawKcal_maintain_tdee2000_returns2000() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 2000, goal: .maintain, paceFraction: 0)
        XCTAssertEqual(result, 2000)
    }

    func test_dailyTargetRawKcal_lose10pct_tdee2000_returns1800() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 2000, goal: .lose, paceFraction: 0.10)
        XCTAssertEqual(result, 1800)
    }

    func test_dailyTargetRawKcal_lose15pct_tdee2000_returns1700() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 2000, goal: .lose, paceFraction: 0.15)
        XCTAssertEqual(result, 1700)
    }

    func test_dailyTargetRawKcal_lose20pct_tdee2000_returns1600() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 2000, goal: .lose, paceFraction: 0.20)
        XCTAssertEqual(result, 1600)
    }

    func test_dailyTargetRawKcal_gain5pct_tdee2000_returns2100() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 2000, goal: .gain, paceFraction: 0.05)
        XCTAssertEqual(result, 2100)
    }

    func test_dailyTargetRawKcal_gain10pct_tdee2000_returns2200() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 2000, goal: .gain, paceFraction: 0.10)
        XCTAssertEqual(result, 2200)
    }

    func test_dailyTargetRawKcal_gain15pct_tdee2000_returns2300() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 2000, goal: .gain, paceFraction: 0.15)
        XCTAssertEqual(result, 2300)
    }

    func test_dailyTargetRawKcal_roundsToNearest10_lose10pct_tdee1750() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 1750, goal: .lose, paceFraction: 0.10)
        XCTAssertEqual(result % 10, 0)
        XCTAssertEqual(result, 1580)
    }

    func test_dailyTargetRawKcal_maintainTDEE2137_roundsToNearest10() {
        let result = PaceKcal.dailyTargetRawKcal(tdee: 2137, goal: .maintain, paceFraction: 0)
        XCTAssertEqual(result % 10, 0)
        XCTAssertEqual(result, 2140)
    }

    func test_dailyTargetKcal_male_lose20pct_tdee1300_clampedToFloor1500() {
        let result = PaceKcal.dailyTargetKcal(tdee: 1300, goal: .lose, paceFraction: 0.10, sex: .male)
        XCTAssertEqual(result, 1500)
    }

    func test_dailyTargetKcal_male_lose20pct_tdee1600_clampedToFloor1500() {
        let result = PaceKcal.dailyTargetKcal(tdee: 1600, goal: .lose, paceFraction: 0.20, sex: .male)
        XCTAssertEqual(result, 1500)
    }

    func test_dailyTargetKcal_male_lose20pct_tdee2000_notClamped() {
        let result = PaceKcal.dailyTargetKcal(tdee: 2000, goal: .lose, paceFraction: 0.20, sex: .male)
        XCTAssertEqual(result, 1600)
    }

    func test_dailyTargetKcal_female_lose20pct_tdee1500_atFloor1200() {
        let result = PaceKcal.dailyTargetKcal(tdee: 1500, goal: .lose, paceFraction: 0.20, sex: .female)
        XCTAssertEqual(result, 1200)
    }

    func test_dailyTargetKcal_male_tdee3500_lose50pct_clampedToTdeeRelativeFloor() {
        let result = PaceKcal.dailyTargetKcal(tdee: 3500, goal: .lose, paceFraction: 0.50, sex: .male)
        XCTAssertEqual(result, 2100)
    }

    func test_dailyTargetKcal_gain_notClamped_tdee2000_gain15pct() {
        let result = PaceKcal.dailyTargetKcal(tdee: 2000, goal: .gain, paceFraction: 0.15, sex: .male)
        XCTAssertEqual(result, 2300)
    }
}
