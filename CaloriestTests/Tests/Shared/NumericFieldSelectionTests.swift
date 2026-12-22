import UIKit
import XCTest
@testable import Caloriest

@MainActor
final class NumericFieldSelectionTests: BaseTestCase {

    private var window: UIWindow!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
    }

    override func tearDownWithError() throws {
        window.isHidden = true
        window = nil
        try super.tearDownWithError()
    }

    private func focusedField(selectsText: Bool, text: String = "250") async -> CaretEndTextField {
        let field = CaretEndTextField(frame: CGRect(x: 0, y: 0, width: 80, height: 30))
        field.selectsTextOnFocus = selectsText
        field.text = text
        window.rootViewController?.view.addSubview(field)
        XCTAssertTrue(field.becomeFirstResponder())
        await Task { @MainActor in }.value
        return field
    }

    private func selectedText(in field: UITextField) -> String? {
        field.selectedTextRange.flatMap(field.text(in:))
    }

    private func clipsItsText(_ field: UITextField) throws -> Bool {
        field.setNeedsLayout()
        field.layoutIfNeeded()
        return try XCTUnwrap(field.subviews.lazy.compactMap { $0 as? UIScrollView }.first).clipsToBounds
    }

    func test_selectingField_selectsItsAmountOnFocus() async {
        let field = await focusedField(selectsText: true)
        XCTAssertEqual(selectedText(in: field), "250")
    }

    func test_plainField_keepsTheCaretOnly() async {
        let field = await focusedField(selectsText: false)
        XCTAssertEqual(selectedText(in: field), "")
    }

    func test_selectingField_doesNotCutTheSelectionHandles() async throws {
        let field = await focusedField(selectsText: true)
        XCTAssertFalse(try clipsItsText(field))
    }

    func test_selectingField_keepsAnAmountWiderThanItselfInside() async throws {
        let field = await focusedField(selectsText: true, text: "12345678901234567890")
        XCTAssertTrue(try clipsItsText(field))
    }
}
