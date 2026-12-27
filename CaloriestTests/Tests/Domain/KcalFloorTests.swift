import XCTest
@testable import Caloriest

@MainActor
final class KcalFloorTests: BaseTestCase {

    func test_effective_male_lowTDEE_is1500() {
        let floor = KcalFloor.effective(for: .male, tdee: 2000)
        XCTAssertEqual(floor, 1500)
    }

    func test_effective_male_highTDEE_is60PercentOfIt() {
        let floor = KcalFloor.effective(for: .male, tdee: 3500)
        XCTAssertEqual(floor, 2100)
    }

    func test_effective_female_lowTDEE_is1200() {
        let floor = KcalFloor.effective(for: .female, tdee: 1600)
        XCTAssertEqual(floor, 1200)
    }

    func test_effective_preferNotToSay_lowTDEE_is1200() {
        let floor = KcalFloor.effective(for: .preferNotToSay, tdee: 1800)
        XCTAssertEqual(floor, 1200)
    }
}
