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

    func test_rawValue_roundTrip_daily_expectedFromSpec() throws {
        let original = reminder(cadence: .daily)
        let decoded = try XCTUnwrap(WeighInReminder(rawValue: original.rawValue))
        assertFieldsEqual(
            decoded, original,
            "Spec (docs/features/weight.md Reminders): 'a Codable Domain struct persisted as one @AppStorage " +
                "JSON string'. Round-tripping through the explicit init(from:)/encode(to:) must reproduce every " +
                "field. Catches: the SIGILL-triggering synthesized-Codable recursion regression, or any single " +
                "field being dropped by the manual coders. Compared field-by-field rather than via '==' — " +
                "WeighInReminder also conforms to RawRepresentable, which makes Swift's stdlib default '==' " +
                "compare rawValue STRINGS instead of fields; see the test-author report's 'Bugs surfaced' " +
                "section for the reproduction."
        )
        XCTAssertFalse(original.rawValue.isEmpty, "rawValue must be a real non-empty JSON payload.")
    }

    func test_rawValue_roundTrip_weekly_expectedFromSpec() throws {
        let original = reminder(cadence: .weekly(weekday: 4))
        let decoded = try XCTUnwrap(WeighInReminder(rawValue: original.rawValue))
        assertFieldsEqual(decoded, original, "Same round-trip guarantee for the .weekly(weekday:) associated value.")
        XCTAssertFalse(original.rawValue.isEmpty)
    }

    func test_rawValue_roundTrip_monthly_expectedFromSpec() throws {
        let original = reminder(cadence: .monthly)
        let decoded = try XCTUnwrap(WeighInReminder(rawValue: original.rawValue))
        assertFieldsEqual(decoded, original, "Same round-trip guarantee for .monthly (relies on anchorDay.day).")
        XCTAssertFalse(original.rawValue.isEmpty)
    }

    func test_rawValue_roundTrip_everyDays_expectedFromSpec() throws {
        let original = reminder(cadence: .everyDays(3))
        let decoded = try XCTUnwrap(WeighInReminder(rawValue: original.rawValue))
        assertFieldsEqual(decoded, original, "Same round-trip guarantee for .everyDays(3).")
        XCTAssertFalse(original.rawValue.isEmpty)
    }

    func test_rawValue_roundTrip_everyWeeks_expectedFromSpec() throws {
        let original = reminder(cadence: .everyWeeks(2))
        let decoded = try XCTUnwrap(WeighInReminder(rawValue: original.rawValue))
        assertFieldsEqual(decoded, original, "Same round-trip guarantee for .everyWeeks(2).")
        XCTAssertFalse(original.rawValue.isEmpty)
    }

    func test_init_garbageRawValue_returnsNil_expectedFromSpec() {
        XCTAssertNil(
            WeighInReminder(rawValue: "not-json-at-all"),
            "Spec: a corrupt/garbage stored string must fail the RawRepresentable initializer rather than " +
                "crash or fabricate a default in-place. Catches: a force-try or force-unwrap on the JSON " +
                "decode that would crash instead of returning nil."
        )
    }

    func test_init_validJsonMissingRequiredKey_returnsNil_expectedFromSpec() {
        XCTAssertNil(
            WeighInReminder(rawValue: #"{"enabled":true,"hour":9,"minute":0}"#),
            "Well-formed JSON missing the required 'cadence' and 'anchorDay' keys must still fail decoding, " +
                "not silently substitute defaults for the missing fields. Catches: a lenient decode that " +
                "tolerates missing keys instead of throwing."
        )
    }

    func test_cadenceMake_daily_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.make(frequency: .daily, weekday: 3, customCount: 9, customUnit: .weeks)
        XCTAssertEqual(
            cadence, .daily,
            "Spec: .daily ignores weekday/customCount/customUnit entirely. Catches: a mutant that leaks the " +
                "unrelated weekday/custom arguments into the daily case."
        )
    }

    func test_cadenceMake_weekly_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.make(frequency: .weekly, weekday: 5, customCount: 9, customUnit: .weeks)
        XCTAssertEqual(cadence, .weekly(weekday: 5), "Spec: .weekly carries the supplied weekday through verbatim.")
    }

    func test_cadenceMake_monthly_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.make(frequency: .monthly, weekday: 5, customCount: 9, customUnit: .weeks)
        XCTAssertEqual(cadence, .monthly, "Spec: .monthly ignores weekday/customCount/customUnit.")
    }

    func test_cadenceMake_customDays_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.make(frequency: .custom, weekday: 5, customCount: 5, customUnit: .days)
        XCTAssertEqual(
            cadence, .everyDays(5),
            "Spec: .custom + .days routes to .everyDays(customCount). Catches: the days/weeks branches swapped."
        )
    }

    func test_cadenceMake_customWeeks_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.make(frequency: .custom, weekday: 5, customCount: 2, customUnit: .weeks)
        XCTAssertEqual(
            cadence, .everyWeeks(2),
            "Spec: .custom + .weeks routes to .everyWeeks(customCount). Catches: the days/weeks branches swapped."
        )
    }

    func test_cadenceAccessors_daily_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.daily
        XCTAssertEqual(cadence.frequency, .daily)
        XCTAssertNil(cadence.weekday, "Spec: .daily carries no weekday.")
        XCTAssertNil(cadence.customCount, "Spec: .daily carries no custom count.")
        XCTAssertNil(cadence.customUnit, "Spec: .daily carries no custom unit.")
    }

    func test_cadenceAccessors_weekly_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.weekly(weekday: 6)
        XCTAssertEqual(cadence.frequency, .weekly)
        XCTAssertEqual(cadence.weekday, 6, "Catches: the weekday accessor reading a different stored field.")
        XCTAssertNil(cadence.customCount)
        XCTAssertNil(cadence.customUnit)
    }

    func test_cadenceAccessors_everyDays_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.everyDays(7)
        XCTAssertEqual(
            cadence.frequency, .custom,
            "Spec: both custom shapes (.everyDays/.everyWeeks) report .custom as their Frequency. Catches: a " +
                "fabricated fifth Frequency case instead of collapsing to .custom."
        )
        XCTAssertNil(cadence.weekday)
        XCTAssertEqual(cadence.customCount, 7)
        XCTAssertEqual(cadence.customUnit, .days, "Catches: .everyDays reporting .weeks as its unit.")
    }

    func test_cadenceAccessors_everyWeeks_expectedFromSpec() {
        let cadence = WeighInReminder.Cadence.everyWeeks(2)
        XCTAssertEqual(cadence.frequency, .custom)
        XCTAssertNil(cadence.weekday)
        XCTAssertEqual(cadence.customCount, 2)
        XCTAssertEqual(cadence.customUnit, .weeks, "Catches: .everyWeeks reporting .days as its unit.")
    }

    func test_customUnitTitle_daysSingular_expectedFromSpec() {
        XCTAssertEqual(WeighInReminder.CustomUnit.days.title(count: 1), "day",
                       "Spec: 'Every [N] [days|weeks]' — count 1 must read singular 'day'.")
    }

    func test_customUnitTitle_daysPlural_expectedFromSpec() {
        XCTAssertEqual(WeighInReminder.CustomUnit.days.title(count: 2), "days")
    }

    func test_customUnitTitle_daysZero_isPlural_boundary_expectedFromSpec() {
        XCTAssertEqual(
            WeighInReminder.CustomUnit.days.title(count: 0), "days",
            "Boundary: only count == 1 is singular; 0 must read plural. Catches: a '<= 1' comparison that " +
                "would wrongly singularize 0 days."
        )
    }

    func test_customUnitTitle_weeksSingular_expectedFromSpec() {
        XCTAssertEqual(WeighInReminder.CustomUnit.weeks.title(count: 1), "week")
    }

    func test_customUnitTitle_weeksPlural_expectedFromSpec() {
        XCTAssertEqual(WeighInReminder.CustomUnit.weeks.title(count: 2), "weeks")
    }

    func test_stored_absentKey_returnsDefault_expectedFromSpec() throws {
        let suiteName = "WeighInReminderTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let stored = WeighInReminder.stored(in: defaults)

        assertFieldsEqual(
            stored, WeighInReminder.default,
            "Spec (docs/features/weight.md Reminders): 'Defaults: daily, 09:00' with enabled false. An empty " +
                "store must read as this exact default, not crash or return some other placeholder. Catches: " +
                "the default constant drifting from the documented 09:00/daily shape."
        )
        XCTAssertFalse(stored.enabled, "The default reminder starts disabled until the user opts in.")
    }

    func test_stored_corruptRawValue_returnsDefault_expectedFromSpec() throws {
        let suiteName = "WeighInReminderTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("{garbage", forKey: WeighInReminder.storageKey)

        let stored = WeighInReminder.stored(in: defaults)

        assertFieldsEqual(
            stored, WeighInReminder.default,
            "Spec: a corrupted stored string must degrade to the default reminder, exactly like an absent " +
                "key, rather than crashing the read path. Catches: stored(in:) force-unwrapping the failable " +
                "RawRepresentable init instead of falling back."
        )
    }

    func test_stored_roundTripsEveryDays3_expectedFromSpec() throws {
        let suiteName = "WeighInReminderTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let written = reminder(enabled: true, cadence: .everyDays(3))
        defaults.set(written.rawValue, forKey: WeighInReminder.storageKey)

        let stored = WeighInReminder.stored(in: defaults)

        assertFieldsEqual(
            stored, written,
            "Spec: a genuinely persisted .everyDays(3) reminder (the custom-cadence shape) must read back " +
                "identically, including its enabled/hour/minute/anchorDay fields. Catches: stored(in:) reading " +
                "the wrong UserDefaults key, or the round-trip losing the custom cadence's associated value."
        )
    }

    func test_clearStored_afterNonDefaultValue_readsBackAsDefault_expectedFromSpec() throws {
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
            "Spec: clearStored must remove the persisted key entirely so a subsequent read falls back to the " +
                "default, exactly like a fresh install. Catches: clearStored writing an empty string instead " +
                "of removing the key, which stored(in:) would then fail to decode into a clean default anyway " +
                "(same observable outcome) but leaves a stray empty-string entry in the store."
        )
    }
}
