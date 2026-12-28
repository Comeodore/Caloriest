import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class MeasurementsJourneyTests: JourneyTestCase {

    private func record(on day: CalendarDay, _ values: [MeasurementKind: Double]) -> BodyMeasurements {
        BodyMeasurements(day: day, values: values)
    }

    func test_savedRecord_hasOnlyTheTypedValues_onThePhoneAndOnTheServer() async throws {
        let phone = try await signedInPhone()
        let measurements = MeasurementsRepository(data: phone.data)
        let typed = record(on: today, [.waist: 90.5, .bicepsRight: 36])

        try await measurements.save(uid: uid, record: typed)

        let stored = await phone.data.value(.measurements)
        XCTAssertEqual(stored, [typed], "What was not measured is absent, not 0.")
        await phone.sync.send()
        XCTAssertEqual(server.changes.count, 1)
        let row = try unwrapped(server.rows(.measurements).first)
        XCTAssertEqual(row.filter { $0.value != .null }, [
            "day": .text(today.iso), "waistCm": .number(90.5), "bicepsRightCm": .number(36)
        ])
        XCTAssertEqual(row.count, 16, "The day and all fifteen values travel, the missing ones as null.")

        await waitUntilNothingWaits(on: phone.data)
        try await measurements.save(uid: uid, record: typed)

        let unsent = await phone.data.value(.unsentChanges)
        XCTAssertEqual(unsent, 0, "Nothing differs, so nothing is sent.")
    }

    func test_whatTheServerWouldRefuse_isNotSaved() async throws {
        let data = try await makeData()
        let measurements = MeasurementsRepository(data: data)
        let refused = [
            record(on: today, [.waist: 90, .hips: 300.1]),
            record(on: today, [.waist: 90, .wristLeft: 4.9])
        ]

        for sheet in refused {
            do {
                try await measurements.save(uid: uid, record: sheet)
                XCTFail("\(sheet) must not be saved")
            } catch {
                XCTAssertTrue(error is MeasurementsError, "\(error)")
            }
        }

        let records = await data.value(.measurements)
        let unsent = await data.value(.unsentChanges)
        XCTAssertEqual(records, [])
        XCTAssertEqual(unsent, 0)
    }

    func test_recordOfADayThatHasNotComeHereYet_isEditedAndCleared() async throws {
        let data = try await makeData()
        let tomorrow = today.adding(days: 1)
        try await data.store.saveMeasurements(record(on: tomorrow, [.waist: 90]).row)
        func save(_ waist: String) async -> Bool {
            let sheet = await MeasurementsViewModel(
                day: tomorrow,
                dayClock: DayClock(),
                records: data.value(.measurements),
                deletions: MeasurementsDeletionCoordinator(),
                repository: MeasurementsRepository(data: data)
            )
            sheet.setText(waist, of: .waist)
            return await sheet.save(uid: uid)
        }

        let isEdited = await save("89.5")
        XCTAssertTrue(isEdited, "It was measured before a flight west.")
        let edited = await data.value(.measurements)
        XCTAssertEqual(edited, [record(on: tomorrow, [.waist: 89.5])])

        let isCleared = await save("")
        XCTAssertTrue(isCleared)
        let cleared = await data.value(.measurements)
        XCTAssertEqual(cleared, [])
    }

    func test_recordWithoutValues_isRemoved_andTheOtherDaysStay() async throws {
        let data = try await makeData()
        let measurements = MeasurementsRepository(data: data)
        let older = record(on: yesterday, [.hips: 100])
        try await measurements.save(uid: uid, record: older)
        try await measurements.save(uid: uid, record: record(on: today, [.waist: 90]))

        try await measurements.save(uid: uid, record: record(on: today, [:]))

        let records = await data.value(.measurements)
        XCTAssertEqual(records, [older])
    }

    func test_deletedRecord_leavesTheServerToo_andAnUndoneOneStaysAsItWas() async throws {
        let phone = try await signedInPhone()
        let measurements = MeasurementsRepository(data: phone.data)
        let kept = record(on: yesterday, [.waist: 91, .calfLeft: 38.5])
        let gone = record(on: today, [.waist: 90])
        try await measurements.save(uid: uid, record: kept)
        try await measurements.save(uid: uid, record: gone)
        let coordinator = MeasurementsDeletionCoordinator()

        coordinator.scheduleDeletion(of: kept, name: "Yesterday", repo: measurements, uid: uid, window: .milliseconds(100))
        coordinator.undo(recordId: kept.id)
        coordinator.scheduleDeletion(of: gone, name: "Today", repo: measurements, uid: uid, window: .milliseconds(200))
        await pollUntil(timeout: 5) { coordinator.pending.isEmpty }

        let records = await phone.data.value(.measurements)
        XCTAssertEqual(records, [kept])
        await phone.sync.send()
        await waitUntilNothingWaits(on: phone.data)
        XCTAssertEqual(server.rows(.measurements).map { $0["day"] }, [.text(yesterday.iso)])
    }

    func test_recordTypedAgainBeforeTheDeletion_isNotDeletedWithTheOldOne() async throws {
        let data = try await makeData()
        let measurements = MeasurementsRepository(data: data)
        let old = record(on: today, [.waist: 90])
        let new = record(on: today, [.waist: 89.5])
        try await measurements.save(uid: uid, record: old)
        let coordinator = MeasurementsDeletionCoordinator()

        coordinator.scheduleDeletion(of: old, name: "Today", repo: measurements, uid: uid, window: .milliseconds(200))
        try await measurements.save(uid: uid, record: new)
        await pollUntil(timeout: 5) { coordinator.pending.isEmpty }

        let records = await data.value(.measurements)
        XCTAssertEqual(records, [new])
    }
}
