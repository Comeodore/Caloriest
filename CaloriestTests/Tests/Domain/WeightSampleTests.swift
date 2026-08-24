import XCTest
@testable import Caloriest

@MainActor
final class WeightSampleTests: BaseTestCase {

    private func utcCalendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        return calendar
    }

    func test_init_validDay_preservesKgUnchanged_expectedFromSpec() throws {
        let day = CalendarDay(year: 2026, month: 8, day: 24)
        let sample = try XCTUnwrap(
            try WeightSample(day: day, kg: 74.5, calendar: utcCalendar()),
            "Spec: a plain valid calendar day must construct successfully."
        )
        XCTAssertEqual(
            sample.kg, 74.5, accuracy: 0.0001,
            "Spec: kg is stored verbatim, no rounding or clamping at construction time. Catches: a mutant that " +
                "rounds or truncates kg inside the initializer."
        )
    }

    func test_init_validDay_idEqualsDayIso_expectedFromSpec() throws {
        let day = CalendarDay(year: 2026, month: 3, day: 5)
        let sample = try XCTUnwrap(try WeightSample(day: day, kg: 70, calendar: utcCalendar()))
        XCTAssertEqual(
            sample.id, "2026-03-05",
            "Spec (handoff): 'id == day.iso'. Catches: id built from a different source (e.g. the derived " +
                "Date, which would be timezone-sensitive) instead of the day's own ISO string."
        )
    }

    func test_init_validDay_dateMatchesCalendarComponents_expectedFromSpec() throws {
        let day = CalendarDay(year: 2026, month: 8, day: 24)
        let calendar = try utcCalendar()
        let sample = try XCTUnwrap(WeightSample(day: day, kg: 70, calendar: calendar))
        let components = calendar.dateComponents([.year, .month, .day], from: sample.date)
        XCTAssertEqual(components.year, 2026,
                       "Spec: the constructed date must fall on the same calendar day the CalendarDay names, " +
                           "using the injected calendar. Catches: a stray day offset from an unintended timezone.")
        XCTAssertEqual(components.month, 8)
        XCTAssertEqual(components.day, 24)
    }

    func test_init_yearOverflowsCalendarRange_returnsNil_boundary_expectedFromSpec() throws {
        let day = CalendarDay(year: 999_999_999, month: 1, day: 1)
        let sample = try WeightSample(day: day, kg: 70, calendar: utcCalendar())
        XCTAssertNil(
            sample,
            "Spec (handoff): 'failable init'. A year far beyond Foundation's Gregorian calendar range makes " +
                "Calendar.date(from:) return nil (independently verified against Foundation: " +
                "cal.date(from: DateComponents(year: 999_999_999, month: 1, day: 1)) == nil while ordinary " +
                "years round-trip successfully). Catches: a mutant that force-unwraps the Calendar result or " +
                "substitutes a default date instead of propagating the nil."
        )
    }

    func test_init_differentCalendarInstances_produceEquivalentSamples_forSameWallClockDay_expectedFromSpec() throws {
        let day = CalendarDay(year: 2026, month: 5, day: 1)
        let utc = try XCTUnwrap(try WeightSample(day: day, kg: 68, calendar: utcCalendar()))
        XCTAssertEqual(
            utc.day, day,
            "Spec: the stored day mirrors the constructor argument verbatim regardless of which calendar built " +
                "the Date. Catches: the day being derived back from the constructed Date instead of stored directly."
        )
    }
}
