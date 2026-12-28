import XCTest
@testable import Caloriest

@MainActor
final class MeasurementsViewModelTests: BaseTestCase {

    private let today = CalendarDay.today()
    private let repository = MockMeasurementsRepository()
    private let deletions = MeasurementsDeletionCoordinator()

    private var lastWeek: CalendarDay {
        today.adding(days: -7)
    }

    private func record(_ day: CalendarDay, _ values: [MeasurementKind: Double]) -> BodyMeasurements {
        BodyMeasurements(day: day, values: values)
    }

    private func moment(day: Int, hour: Int) throws -> Date {
        try XCTUnwrap(AppCalendar.shared.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)))
    }

    private func makeVM(
        day: CalendarDay? = nil,
        records: [BodyMeasurements] = [],
        clock: DayClock = DayClock()
    ) -> MeasurementsViewModel {
        MeasurementsViewModel(day: day ?? clock.today, dayClock: clock, records: records, deletions: deletions, repository: repository)
    }

    func test_twoTypedFields_areSaved_andTheHintsOfTheOthersAreNot() async {
        let vm = makeVM(records: [record(lastWeek, [.waist: 91.2, .hips: 102.4, .neck: 39.1])])
        XCTAssertEqual(vm.placeholder(of: .hips), DecimalText.shown("102.4"))
        XCTAssertEqual(vm.placeholder(of: .chest), "—", "Never measured, so there is nothing to show.")
        XCTAssertEqual(vm.text(of: .hips), "")

        vm.setText("90.5", of: .waist)
        vm.setText("36", of: .bicepsRight)
        let isSaved = await vm.save(uid: "u")

        XCTAssertTrue(isSaved)
        XCTAssertEqual(repository.saved, [record(today, [.waist: 90.5, .bicepsRight: 36])])
    }

    func test_clearedField_removesItsValue_andTheRestStays() async {
        let vm = makeVM(records: [record(today, [.waist: 90.5, .hips: 101])])
        XCTAssertEqual(vm.text(of: .waist), "90.5")
        XCTAssertEqual(vm.placeholder(of: .chest), "—", "A stored record says what was not measured.")

        vm.setText("", of: .waist)
        vm.leave(.waist)
        let isSaved = await vm.save(uid: "u")

        XCTAssertTrue(isSaved)
        XCTAssertEqual(repository.saved, [record(today, [.hips: 101])])
    }

    func test_anotherDay_showsItsRecord() {
        let vm = makeVM(records: [record(lastWeek, [.waist: 92]), record(today, [.waist: 90.5, .hips: 101])])
        vm.setText("70", of: .thighLeft)

        vm.show(lastWeek)

        XCTAssertEqual(vm.text(of: .waist), "92")
        XCTAssertEqual(vm.text(of: .hips), "")
        XCTAssertEqual(vm.text(of: .thighLeft), "", "What was typed belonged to the other day.")
        XCTAssertFalse(vm.hasChanges)
    }

    func test_nothingTyped_isNotSaved_andAsksForAMeasurement() async {
        let vm = makeVM(records: [record(lastWeek, [.waist: 92])])

        let isSaved = await vm.save(uid: "u")

        XCTAssertFalse(isSaved)
        XCTAssertEqual(repository.saved, [])
        XCTAssertEqual(vm.problem, "Enter at least 1 measurement")
        XCTAssertEqual(vm.fieldToFix, .neck)
    }

    func test_openedRecordWithoutChanges_closesWithoutASave() async {
        let vm = makeVM(day: lastWeek, records: [record(lastWeek, [.waist: 92])])

        XCTAssertNil(vm.problem)
        let isDone = await vm.save(uid: "u")

        XCTAssertTrue(isDone)
        XCTAssertEqual(repository.saved, [])
    }

    func test_dayChangesUnderTheOpenSheet_theRecordStaysOnItsDay() async throws {
        let evening = try moment(day: 26, hour: 22)
        let nextMorning = try moment(day: 27, hour: 8)
        var now = evening
        let clock = DayClock { now }
        let opened = CalendarDay(year: 2026, month: 12, day: 26)
        let newDay = CalendarDay(year: 2026, month: 12, day: 27)
        let vm = makeVM(clock: clock)
        vm.setText("90", of: .waist)
        XCTAssertEqual(RelativeDayLabel.of(vm.day, relativeTo: vm.today), .today)

        now = nextMorning
        clock.refresh()

        XCTAssertEqual(RelativeDayLabel.of(vm.day, relativeTo: vm.today), .yesterday)
        let isSaved = await vm.save(uid: "u")
        XCTAssertTrue(isSaved)
        XCTAssertEqual(repository.saved, [record(opened, [.waist: 90])])

        vm.show(newDay)

        XCTAssertEqual(vm.day, newDay, "The calendar offers the day that has begun.")
    }

    func test_dayThatHasNotBegun_cannotBeChosen() {
        let vm = makeVM()
        vm.setText("90", of: .waist)

        vm.show(today.adding(days: 1))

        XCTAssertEqual(vm.day, today)
        XCTAssertEqual(vm.text(of: .waist), "90")
    }

    func test_valueOutsideItsLimits_isNotSaved_andItsFieldIsNamed() async {
        let vm = makeVM()
        vm.setText("90", of: .waist)
        vm.setText("301", of: .hips)

        let isSaved = await vm.save(uid: "u")

        XCTAssertFalse(isSaved)
        XCTAssertEqual(repository.saved, [])
        XCTAssertEqual(vm.problem, "Enter 5 to 300\(nbsp)cm")
        XCTAssertEqual(vm.fieldToFix, .hips)
    }

    func test_failedSave_keepsWhatWasTyped_andCanBeTriedAgain() async {
        repository.saveError = MeasurementsError.outOfRange
        let vm = makeVM()
        vm.setText("90", of: .waist)

        let isSaved = await vm.save(uid: "u")

        XCTAssertFalse(isSaved)
        XCTAssertTrue(vm.saveFailed)
        XCTAssertFalse(vm.saving)
        XCTAssertEqual(vm.text(of: .waist), "90")
    }

    func test_savingADayWhoseDeletionWaits_cancelsTheDeletion() async {
        deletions.scheduleDeletion(of: record(today, [.waist: 90]), name: "", repo: repository, uid: "u", window: .seconds(60))
        let vm = makeVM()
        vm.setText("89", of: .waist)

        let isSaved = await vm.save(uid: "u")

        XCTAssertTrue(isSaved)
        XCTAssertTrue(deletions.pending.isEmpty)
        XCTAssertEqual(repository.deleted, [])
    }
}
