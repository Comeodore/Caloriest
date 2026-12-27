import XCTest
@testable import Caloriest

@MainActor
final class WeighInReminderTests: BaseTestCase {

    private func reminder(
        enabled: Bool = true,
        cadence: WeighInReminder.Cadence,
        hour: Int = 7,
        minute: Int = 15,
        anchorDay: CalendarDay = CalendarDay(year: 2026, month: 6, day: 10)
    ) -> WeighInReminder {
        WeighInReminder(enabled: enabled, cadence: cadence, hour: hour, minute: minute, anchorDay: anchorDay)
    }

    private func assertFieldsEqual(
        _ lhs: WeighInReminder,
        _ rhs: WeighInReminder,
        _ message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(lhs.enabled, rhs.enabled, message, file: file, line: line)
        XCTAssertEqual(lhs.cadence, rhs.cadence, message, file: file, line: line)
        XCTAssertEqual(lhs.hour, rhs.hour, message, file: file, line: line)
        XCTAssertEqual(lhs.minute, rhs.minute, message, file: file, line: line)
        XCTAssertEqual(lhs.anchorDay, rhs.anchorDay, message, file: file, line: line)
    }

    func test_cadenceMake_customDays() {
        let cadence = WeighInReminder.Cadence.make(frequency: .custom, weekday: 5, customCount: 5, customUnit: .days)
        XCTAssertEqual(
            cadence, .everyDays(5),
            ".custom + .days routes to .everyDays(customCount). Catches: the days/weeks branches swapped."
        )
    }

    func test_cadenceMake_customWeeks() {
        let cadence = WeighInReminder.Cadence.make(frequency: .custom, weekday: 5, customCount: 2, customUnit: .weeks)
        XCTAssertEqual(
            cadence, .everyWeeks(2),
            ".custom + .weeks routes to .everyWeeks(customCount). Catches: the days/weeks branches swapped."
        )
    }

    func test_cadenceAccessors_everyWeeks() {
        let cadence = WeighInReminder.Cadence.everyWeeks(2)
        XCTAssertEqual(cadence.frequency, .custom)
        XCTAssertNil(cadence.weekday)
        XCTAssertEqual(cadence.customCount, 2)
        XCTAssertEqual(cadence.customUnit, .weeks, "Catches: .everyWeeks reporting .days as its unit.")
    }

    func test_stored_readsBackTheSavedReminder() throws {
        let suiteName = "WeighInReminderTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let written = reminder(enabled: true, cadence: .everyDays(3))
        defaults.set(written.rawValue, forKey: WeighInReminder.storageKey)

        let stored = WeighInReminder.stored(in: defaults)

        assertFieldsEqual(
            stored, written,
            "A genuinely persisted .everyDays(3) reminder (the custom-cadence shape) must read back identically, " +
                "including its enabled/hour/minute/anchorDay fields. Catches: stored(in:) reading the wrong " +
                "UserDefaults key, or the round-trip losing the custom cadence's associated value."
        )
    }

    func test_clearStored_readsBackAsTheDefault() throws {
        let suiteName = "WeighInReminderTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let written = reminder(enabled: true, cadence: .weekly(weekday: 3), hour: 20, minute: 45)
        defaults.set(written.rawValue, forKey: WeighInReminder.storageKey)
        assertFieldsEqual(WeighInReminder.stored(in: defaults), written, "Precondition: the non-default value is stored.")

        WeighInReminder.clearStored(in: defaults)

        assertFieldsEqual(
            WeighInReminder.stored(in: defaults), WeighInReminder.default,
            "clearStored must remove the persisted key entirely so a subsequent read falls back to the default, " +
                "exactly like a fresh install. Catches: clearStored writing an empty string instead of removing the " +
                "key, which stored(in:) would then fail to decode into a clean default anyway (same observable " +
                "outcome) but leaves a stray empty-string entry in the store."
        )
    }
}
