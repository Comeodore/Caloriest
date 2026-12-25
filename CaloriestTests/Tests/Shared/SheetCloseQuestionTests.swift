import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class SheetCloseQuestionTests: BaseTestCase {

    @Observable
    final nonisolated class Model {
        var isPresented = true
        var hasUnsavedWork = true
        var showsInner = false
        var questions = 0
        var innerQuestions = 0
        var showsWheel = false
        var kg = 80.0
    }

    private struct Host: View {

        @Bindable var model: Model

        var body: some View {
            Color.clear.sheet(isPresented: $model.isPresented) {
                VStack {
                    if model.showsInner {
                        Text("Inner").asksBeforeClosing(true) { model.innerQuestions += 1 }
                    }
                    if model.showsWheel {
                        WeightWheel(kg: $model.kg)
                    }
                }
                .asksBeforeClosing(model.hasUnsavedWork || model.kg != 80) { model.questions += 1 }
            }
        }
    }

    private var window: UIWindow!
    private var model: Model!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    override func setUp() async throws {
        try await super.setUp()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        model = Model()
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Host(model: model))
        window.makeKeyAndVisible()
    }

    override func tearDown() async throws {
        window.rootViewController?.dismiss(animated: false)
        window.isHidden = true
        window = nil
        model = nil
        try await super.tearDown()
    }

    private var sheet: UIPresentationController? {
        window.rootViewController?.presentedViewController?.presentationController
    }

    private func swipeDown() -> Bool {
        guard let sheet, let delegate = sheet.delegate else { return false }
        let mayClose = delegate.presentationControllerShouldDismiss?(sheet) ?? true
        if !mayClose || sheet.presentedViewController.isModalInPresentation {
            delegate.presentationControllerDidAttemptToDismiss?(sheet)
            return false
        }
        return true
    }

    private func waitForGuard() async {
        await pollUntil(timeout: 5) { self.sheet?.delegate.map { String(describing: type(of: $0)).contains("SheetCloseRelay") } == true }
    }

    private func showWheelWithNothingChanged() async throws -> WheelPickerView {
        await waitForGuard()
        model.hasUnsavedWork = false
        model.showsWheel = true
        await pollUntil(timeout: 5) {
            self.sheet?.presentedViewController.isModalInPresentation == false && self.wheel?.textInTheMiddle.isEmpty == false
        }
        return try XCTUnwrap(wheel)
    }

    private var wheel: WheelPickerView? {
        sheet?.presentedViewController.view.descendants(of: WheelPickerView.self).first
    }

    func test_swipeDown_whileAWheelStandsBetweenRows_onANewValue_asks() async throws {
        let wheel = try await showWheelWithNothingChanged()
        wheel.roll(byRows: 3.3, inComponent: 1)
        XCTAssertEqual(model.kg, 80, "the wheel has not come to rest yet")

        XCTAssertFalse(swipeDown())

        XCTAssertEqual(model.kg, 83, accuracy: 0.0001)
        XCTAssertEqual(model.questions, 1)
    }

    func test_swipeDown_whileAWheelStandsBetweenRows_nearestToTheOldValue_closes() async throws {
        let wheel = try await showWheelWithNothingChanged()
        wheel.roll(byRows: 0.3, inComponent: 1)

        XCTAssertTrue(swipeDown())

        XCTAssertEqual(model.kg, 80, accuracy: 0.0001)
        XCTAssertEqual(model.questions, 0)
    }

    func test_swipeDown_withUnsavedWork_asksInsteadOfClosing() async {
        await waitForGuard()
        XCTAssertFalse(swipeDown())
        XCTAssertEqual(model.questions, 1)
    }

    func test_swipeDown_withNothingToLose_closes() async throws {
        await waitForGuard()
        model.hasUnsavedWork = false
        await pollUntil(timeout: 5) { self.sheet?.presentedViewController.isModalInPresentation == false && self.swipeDown() }
        let sheet = try XCTUnwrap(sheet)
        let delegate = try XCTUnwrap(sheet.delegate)
        await withCheckedContinuation { closed in
            sheet.presentedViewController.dismiss(animated: false) { closed.resume() }
        }
        delegate.presentationControllerDidDismiss?(sheet)
        await pollUntil(timeout: 5) { self.model.isPresented == false }
    }

    func test_innerScreenWithUnsavedWork_asksInsteadOfTheSheet_andGivesTheQuestionBack() async {
        await waitForGuard()
        model.showsInner = true
        await pollUntil(timeout: 5) {
            _ = self.swipeDown()
            return self.model.innerQuestions > 0
        }
        model.showsInner = false
        let before = model.questions
        await pollUntil(timeout: 5) {
            _ = self.swipeDown()
            return self.model.questions > before
        }
    }
}
