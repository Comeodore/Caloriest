@testable import Caloriest
import CaloriestShared
import XCTest

@MainActor
final class KcalFloorTests: BaseTestCase {

    func test_nhlbi_male_returns1500_matchesNBK2004() {
        XCTAssertEqual(KcalFloor.nhlbi(for: .male), 1500)
    }

    func test_nhlbi_female_returns1200_matchesNBK2004() {
        XCTAssertEqual(KcalFloor.nhlbi(for: .female), 1200)
    }

    func test_nhlbi_preferNotToSay_returns1200_matchesNBK2004() {
        XCTAssertEqual(KcalFloor.nhlbi(for: .preferNotToSay), 1200)
    }

    func test_effective_male_lowTDEE_flatFloorWins() {
        let floor = KcalFloor.effective(for: .male, tdee: 2000)
        let tdeeRelative = Int((2000 * 0.6).rounded())
        XCTAssertEqual(tdeeRelative, 1200)
        XCTAssertEqual(floor, 1500)
    }

    func test_effective_male_highTDEE_tdeeRelativeFloorWins() {
        let floor = KcalFloor.effective(for: .male, tdee: 3500)
        let tdeeRelative = Int((3500 * 0.6).rounded())
        XCTAssertEqual(tdeeRelative, 2100)
        XCTAssertEqual(floor, 2100)
    }

    func test_effective_female_lowTDEE_flatFloorWins() {
        let floor = KcalFloor.effective(for: .female, tdee: 1600)
        let tdeeRelative = Int((1600 * 0.6).rounded())
        XCTAssertEqual(tdeeRelative, 960)
        XCTAssertEqual(floor, 1200)
    }

    func test_effective_female_highTDEE_tdeeRelativeFloorWins() {
        let floor = KcalFloor.effective(for: .female, tdee: 3000)
        let tdeeRelative = Int((3000 * 0.6).rounded())
        XCTAssertEqual(tdeeRelative, 1800)
        XCTAssertEqual(floor, 1800)
    }

    func test_effective_preferNotToSay_lowTDEE_flatFloorWins() {
        let floor = KcalFloor.effective(for: .preferNotToSay, tdee: 1800)
        let tdeeRelative = Int((1800 * 0.6).rounded())
        XCTAssertEqual(tdeeRelative, 1080)
        XCTAssertEqual(floor, 1200)
    }

    func test_effective_male_tdeeExactly2500_flatFloorWins() {
        let floor = KcalFloor.effective(for: .male, tdee: 2500)
        XCTAssertEqual(floor, 1500)
    }

    func test_effective_male_tdee2600_tdeeRelativeWins() {
        let floor = KcalFloor.effective(for: .male, tdee: 2600)
        let tdeeRelative = Int((2600 * 0.6).rounded())
        XCTAssertEqual(tdeeRelative, 1560)
        XCTAssertEqual(floor, 1560)
    }

    func test_effective_female_tdeeExactly2000_floorIs1200() {
        let floor = KcalFloor.effective(for: .female, tdee: 2000)
        XCTAssertEqual(floor, 1200)
    }

    func test_effective_isMaxOfFlatAndTdeeRelative_invariant() {
        let tdeeValues: [Double] = [1200, 1500, 2000, 2500, 3000, 3500]
        for tdee in tdeeValues {
            let flat = KcalFloor.nhlbi(for: .male)
            let tdeeRelative = Int((tdee * 0.6).rounded())
            let expected = max(flat, tdeeRelative)
            XCTAssertEqual(KcalFloor.effective(for: .male, tdee: tdee), expected)
        }
    }
}
