import XCTest
@testable import Caloriest

@MainActor
final class WeightLogViewModelTests: BaseTestCase {

    private func makeVM(
        initialKg: Double? = 70,
        day: CalendarDay = CalendarDay(year: 2026, month: 3, day: 15),
        repository: WeightRepositoryProtocol = MockWeightRepository()
    ) -> WeightLogViewModel {
        WeightLogViewModel(initialKg: initialKg, day: day, repository: repository)
    }

    func test_impossibleWeight_isKeptAsTyped_andNotSaved() async {
        let repository = MockWeightRepository()
        let vm = makeVM(initialKg: 72.4, repository: repository)
        vm.setText("725")

        let result = await vm.save(uid: "user-1")

        XCTAssertFalse(result)
        XCTAssertEqual(vm.text, "725")
        XCTAssertEqual(repository.upsertCallCount, 0)
    }

    func test_weightFarFromThePrevious_isAskedAbout_thenSavedAsTyped() async {
        let repository = MockWeightRepository()
        let vm = makeVM(initialKg: 72.4, repository: repository)
        vm.setText("220")

        let result = await vm.save(uid: "user-1")

        XCTAssertFalse(result)
        XCTAssertEqual(vm.kgToConfirm, 220)
        XCTAssertEqual(repository.upsertCallCount, 0)

        let confirmed = await vm.saveConfirmed(uid: "user-1")

        XCTAssertTrue(confirmed)
        XCTAssertEqual(repository.upsertLastKg, 220)
    }

    func test_save_writesTheWeightOfThatDay() async {
        let repository = MockWeightRepository()
        let day = CalendarDay(year: 2026, month: 3, day: 15)
        let vm = makeVM(initialKg: 70, day: day, repository: repository)
        vm.setText("71")

        _ = await vm.save(uid: "user-1")

        XCTAssertEqual(repository.upsertLastUid, "user-1")
        XCTAssertEqual(repository.upsertLastDay, day)
    }

    func test_failedSave_isShown_andCanBeTriedAgain() async {
        let repository = MockWeightRepository()
        repository.upsertError = NSError(domain: "test.weight", code: 2)
        let vm = makeVM(initialKg: 70, repository: repository)
        vm.setText("72")

        let result = await vm.save(uid: "user-4")

        XCTAssertFalse(result, "A thrown repository error must surface as a false return.")
        XCTAssertTrue(vm.saveFailed, "A failure keeps the sheet open with an inline error (VM saveFailed).")
        XCTAssertFalse(vm.saving, "saving must reset to false on the error path too, not only on success.")
    }
}
