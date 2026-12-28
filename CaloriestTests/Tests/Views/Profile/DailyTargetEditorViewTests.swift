import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class DailyTargetEditorViewTests: BaseTestCase {

    private let repository = MockProfileRepository()
    private var window: UIWindow!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    override func tearDown() async throws {
        window?.endEditing(true)
        window?.rootViewController = nil
        window?.isHidden = true
        window = nil
        try await super.tearDown()
    }

    private func showEditor() throws -> DailyTargetEditorViewModel {
        let vm = DailyTargetEditorViewModel(
            sex: .male,
            initialKcal: 2000,
            initialMacrosG: nil,
            maintenanceKcal: nil,
            repository: repository
        )
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: DailyTargetEditorView(uid: "user", viewModel: vm))
        window.makeKeyAndVisible()
        return vm
    }

    private var fields: [CaretEndTextField] {
        window.descendants(of: CaretEndTextField.self)
    }

    func test_failedSave_isToldOnTheScreen() async throws {
        repository.updateDailyTargetError = NSError(domain: "test.save", code: 1)
        let vm = try showEditor()
        vm.setTargetKcal(1800)

        try await tapButton("Save", in: window)

        try await see("Couldn't save. Try again.", in: window)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 1)
    }

    func test_numberRaisedByCancel_isNotTold_whileTheAppAsksWhetherToDiscard() async throws {
        let vm = try showEditor()
        await pollUntil(timeout: 10) { !self.fields.isEmpty }
        let calories = try XCTUnwrap(fields.first { $0.text == "2000" })
        calories.becomeFirstResponder()
        vm.setTargetKcal(900)

        try await tapButton("Cancel", in: window)

        await pollUntil(timeout: 10) { self.window.rootViewController?.presentedViewController is UIAlertController }
        XCTAssertEqual(vm.targetKcal, 1500)
        XCTAssertTrue(vm.floorClamped, "It is told only to a user who keeps editing.")
    }

    func test_macrosOverTheLimit_takeTheCursorToTheLastTypedOne() async throws {
        let vm = try showEditor()
        vm.switchMode(to: .custom)
        for (macro, grams) in zip(Macro.allCases, ["500", "500", "999"]) {
            vm.setText(grams, of: macro)
        }

        try await tapButton("Save", in: window)

        await pollUntil(timeout: 10) { self.fields.first(where: \.isFirstResponder)?.text == "999" }
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
    }
}
