import UIKit
import XCTest
@testable import Caloriest

@MainActor
final class NumericFieldTapTests: BaseTestCase {

    private final class List: UIScrollView {

        private(set) var asked: [CGRect] = []

        override func scrollRectToVisible(_ rect: CGRect, animated: Bool) {
            asked.append(rect)
            super.scrollRectToVisible(rect, animated: animated)
        }

        func forgetWhatWasAsked() {
            asked = []
        }
    }

    private var window: UIWindow!
    private var list: List!
    private var tapsHandled = 0
    private var field: CaretEndTextField!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        list = List(frame: CGRect(x: 0, y: 100, width: 300, height: 200))
        list.contentInsetAdjustmentBehavior = .never
        list.contentSize = CGSize(width: 300, height: 1000)
        field = CaretEndTextField(frame: CGRect(x: 0, y: 400, width: 80, height: 40))
        field.inputView = UIView()
        list.addSubview(field)
        window.rootViewController?.view.addSubview(list)
    }

    override func tearDownWithError() throws {
        window.endEditing(true)
        window.isHidden = true
        field = nil
        list = nil
        window = nil
        try super.tearDownWithError()
    }

    private func focusAndWaitForTheListToRest() async {
        XCTAssertTrue(field.becomeFirstResponder())
        var lastOffset = list.contentOffset.y
        var restsSince = Date()
        await pollUntil(timeout: 10) {
            if self.list.contentOffset.y != lastOffset {
                lastOffset = self.list.contentOffset.y
                restsSince = Date()
            }
            return self.list.bounds.contains(self.field.frame) && Date().timeIntervalSince(restsSince) > 0.4
        }
    }

    @objc
    private func tapIsHandled() {
        tapsHandled += 1
    }

    private func tapField() async throws {
        let taps = (field.gestureRecognizers ?? []).filter { String(describing: type(of: $0)).contains("GlideStoppingTap") }
        let tap = try XCTUnwrap(taps.first)
        tap.addTarget(self, action: #selector(tapIsHandled))
        list.forgetWhatWasAsked()
        tap.state = .ended
        await pollUntil(timeout: 10) { self.tapsHandled == 1 }
    }

    func test_tapOnTheFocusedField_halfUnderTheEdge_bringsItWhollyIntoView() async throws {
        await focusAndWaitForTheListToRest()
        list.contentOffset.y = 220
        XCTAssertFalse(list.bounds.contains(field.frame), "half of the field is hidden")

        try await tapField()

        XCTAssertEqual(list.asked, [field.frame], "the tap asks the list to show the whole field")
        await pollUntil(timeout: 10) { self.list.bounds.contains(self.field.frame) }
        XCTAssertTrue(field.isFirstResponder)
    }

    func test_tapOnAFieldWithoutFocus_doesNotMoveTheList() async throws {
        list.contentOffset.y = 220

        try await tapField()

        XCTAssertEqual(list.asked, [])
        XCTAssertEqual(list.contentOffset.y, 220)
    }
}
