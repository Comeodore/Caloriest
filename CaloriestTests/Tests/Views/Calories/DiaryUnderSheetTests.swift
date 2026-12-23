import XCTest
@testable import Caloriest

@MainActor
final class DiaryUnderSheetTests: BaseTestCase {

    private let oats = DiaryEntry.makeMock(id: "oats", grams: 60)
    private let banana = DiaryEntry.makeMock(id: "banana", grams: 120)
    private let bread = DiaryEntry.makeMock(id: "bread", grams: 40)

    func test_deletionCommittedUnderTheSheet_leavesTheListAtOnce() {
        let shown = CaloriesView.DayContent.loaded([oats, banana])

        XCTAssertEqual(shown.updated(to: [oats], isCoveredBySheet: true), .loaded([oats]))
    }

    func test_foodAddedUnderTheSheet_waits_andAGoneRowDoesNotComeBackWithIt() {
        let shown = CaloriesView.DayContent.loaded([oats, banana])

        let covered = shown.updated(to: [oats, bread], isCoveredBySheet: true)
        XCTAssertEqual(covered, .loaded([oats]))
        XCTAssertEqual(covered.updated(to: [oats, bread], isCoveredBySheet: false), .loaded([oats, bread]))
    }

    func test_amountChangedUnderTheSheet_isShownWhenTheSheetLeaves() {
        let more = DiaryEntry.makeMock(id: "oats", grams: 90)
        let shown = CaloriesView.DayContent.loaded([oats])

        let covered = shown.updated(to: [more], isCoveredBySheet: true)
        XCTAssertEqual(covered, .loaded([oats]))
        XCTAssertEqual(covered.updated(to: [more], isCoveredBySheet: false), .loaded([more]))
    }

    func test_dayThatIsStillLoading_isFilledEvenUnderTheSheet() {
        XCTAssertEqual(CaloriesView.DayContent.loading.updated(to: [oats], isCoveredBySheet: true), .loaded([oats]))
    }
}
