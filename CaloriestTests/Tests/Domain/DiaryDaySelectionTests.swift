import XCTest
@testable import Caloriest

@MainActor
final class DiaryDaySelectionTests: BaseTestCase {

    private let monday = CalendarDay(year: 2026, month: 12, day: 21)
    private let tuesday = CalendarDay(year: 2026, month: 12, day: 22)
    private let wednesday = CalendarDay(year: 2026, month: 12, day: 23)
    private let evening = Date(timeIntervalSince1970: 1_798_000_000)

    private func hours(_ value: Double) -> Date {
        evening.addingTimeInterval(value * 3600)
    }

    func test_onToday_showsTheNewTodayWhenTheDayChanges() {
        var selection = DiaryDaySelection(today: tuesday, at: evening)
        selection.follow(today: wednesday, at: hours(0.1))
        XCTAssertEqual(selection.day, wednesday)
    }

    func test_onAnotherDay_justUsed_staysPut() {
        var selection = DiaryDaySelection(today: tuesday, at: evening)
        selection.choose(monday, at: evening)
        selection.follow(today: wednesday, at: hours(0.1))
        XCTAssertEqual(selection.day, monday)
    }

    func test_onAnotherDay_returnAfterTheNight_startsAtToday() {
        var selection = DiaryDaySelection(today: tuesday, at: evening)
        selection.choose(monday, at: evening)
        selection.noteUse(at: hours(0.5))
        selection.follow(today: wednesday, at: hours(9))
        XCTAssertEqual(selection.day, wednesday)
    }

    func test_keptAtTheChange_thenReturnInTheMorning_startsAtToday() {
        var selection = DiaryDaySelection(today: tuesday, at: evening)
        selection.choose(monday, at: evening)
        selection.follow(today: wednesday, at: hours(0.1))
        selection.noteUse(at: hours(0.2))
        selection.follow(today: wednesday, at: hours(6))
        XCTAssertEqual(selection.day, wednesday)
    }

    func test_sameDay_longPause_keepsTheChosenDay() {
        var selection = DiaryDaySelection(today: tuesday, at: evening)
        selection.choose(monday, at: evening)
        selection.follow(today: tuesday, at: hours(5))
        XCTAssertEqual(selection.day, monday)
    }

    func test_chosenTomorrow_isTodayAfterTheChange_andFollowsFromThere() {
        var selection = DiaryDaySelection(today: tuesday, at: evening)
        selection.choose(wednesday, at: evening)
        selection.follow(today: wednesday, at: hours(0.1))
        XCTAssertEqual(selection.day, wednesday)
        selection.follow(today: wednesday.adding(days: 1), at: hours(0.2))
        XCTAssertEqual(selection.day, wednesday.adding(days: 1))
    }

    func test_travellingWest_followsTodayBackwards() {
        var selection = DiaryDaySelection(today: wednesday, at: evening)
        selection.follow(today: tuesday, at: hours(1))
        XCTAssertEqual(selection.day, tuesday)
    }
}
