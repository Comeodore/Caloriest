import XCTest
@testable import Caloriest

@MainActor
final class OnboardingDraftViewModelTests: BaseTestCase {

    func test_targetBelowTheSafeMinimum_leavesOnlyTheGentlestPace_andTheMinimumApplies() throws {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = try TestDates.dateOfBirth(age: 84)
        vm.heightCm = 160
        vm.currentKg = 55
        vm.activity = .sedentary
        vm.goal = .lose
        vm.paceFraction = 0.20

        XCTAssertEqual(vm.ageYears, 84,
                       "Worked-example pre-condition: age 84")
        XCTAssertEqual(vm.bmr ?? .nan, 1135.0, accuracy: 0.01,
                       "Mifflin male = 10×55 + 6.25×160 − 5×84 + 5 = 1135")
        XCTAssertEqual(vm.tdee ?? .nan, 1362.0, accuracy: 0.01,
                       "TDEE = 1135 × 1.2 = 1362")
        XCTAssertEqual(vm.paceFraction, 0.10, accuracy: 0.0001,
                       "Lose stops are filtered by the safe minimum; no stop reaches 1500, so the gentlest one is left")
        XCTAssertEqual(vm.dailyKcalRaw, 1230,
                       "dailyKcalRaw = round(1362 × 0.90 / 10) × 10 = round(122.58) × 10 = 1230")
        let floor = KcalFloor.effective(for: .male, tdee: 1362.0)
        XCTAssertEqual(floor, 1500,
                       "Effective floor = max(1500, 0.6×1362=817) = 1500")
        XCTAssertTrue(vm.floorEngaged,
                      "floorEngaged true when dailyKcalRaw (1230) < effective floor (1500)")
    }
}
