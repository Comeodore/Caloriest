import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class DayCellHeightTests: BaseTestCase {

    private let today = CalendarDay(year: 2026, month: 12, day: 22)

    private func height(day: CalendarDay, hasFood: Bool, offered: CGFloat) -> CGFloat {
        let cell = DayCell(day: day, selected: today, today: today, hasFood: hasFood) { _ in }
        return UIHostingController(rootView: cell).sizeThatFits(in: CGSize(width: 53, height: offered)).height
    }

    func test_everyDay_isAsHighAsTheMonthExpects() {
        let yesterday = CalendarDay(year: 2026, month: 12, day: 21)
        for (day, hasFood) in [(today, true), (yesterday, true), (yesterday, false)] {
            XCTAssertEqual(height(day: day, hasFood: hasFood, offered: 0), DayCell.height, accuracy: 0.5)
        }
    }

    func test_day_takesTheWholeRow_soATapBetweenTheWeeksCounts() {
        XCTAssertEqual(height(day: today, hasFood: true, offered: 60), 60, accuracy: 0.5)
    }
}
