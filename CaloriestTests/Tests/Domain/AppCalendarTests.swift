import XCTest
@testable import Caloriest

@MainActor
final class AppCalendarTests: BaseTestCase {

    func test_formatted_followsTheOrderOfTheRegion() {
        let day = CalendarDay(year: 2026, month: 12, day: 22)
        let expected = [
            "en_US": "Tue, December 22",
            "en_GB": "Tue 22 December"
        ]
        for (identifier, text) in expected {
            XCTAssertEqual(
                AppCalendar.formatted(day, format: "EEE, d MMMM", locale: Locale(identifier: identifier)),
                text,
                identifier
            )
        }
    }
}
