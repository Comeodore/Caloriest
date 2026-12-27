import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class FocusedFieldVisibilityTests: BaseTestCase {

    private static let barWithRoundButtons: CGFloat = 72
    private static let barWithAddButton: CGFloat = 76

    private static var keyboardHasComeUp = false

    private var window: UIWindow!
    private var keyboardTop: CGFloat?
    private var timesKeyboardLeft = 0

    @Observable
    final class FocusedRow {
        var index: Int? = 0
    }

    private struct TwoNumbers: View {
        let focus: FocusedRow

        var body: some View {
            VStack {
                ForEach(0..<2, id: \.self) { row in
                    NumericTextField(
                        text: .constant(""),
                        isFocused: Binding(
                            get: { self.focus.index == row },
                            set: { isFocused in
                                if isFocused {
                                    self.focus.index = row
                                } else if self.focus.index == row {
                                    self.focus.index = nil
                                }
                            }
                        ),
                        limit: .amount(isLiquid: false),
                        font: .systemFont(ofSize: 17),
                        textColor: .label,
                        tintColor: .label
                    ) { _ in }
                        .frame(height: 44)
                }
            }
        }
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    override func setUp() async throws {
        try await super.setUp()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(keyboardShown), name: UIResponder.keyboardDidShowNotification, object: nil)
        center.addObserver(self, selector: #selector(keyboardHidden), name: UIResponder.keyboardDidHideNotification, object: nil)
        center.addObserver(self, selector: #selector(keyboardLeaves), name: UIResponder.keyboardWillHideNotification, object: nil)
        try await waitForTheFirstKeyboardOfThePhone()
    }

    override func tearDown() async throws {
        window?.endEditing(true)
        if keyboardTop != nil {
            await pollUntil(timeout: 10) { self.keyboardTop == nil }
        }
        NotificationCenter.default.removeObserver(self)
        window?.isHidden = true
        window = nil
        try await super.tearDown()
    }

    @objc private func keyboardShown(_ note: Notification) {
        keyboardTop = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect)?.minY
    }

    @objc private func keyboardHidden() {
        keyboardTop = nil
    }

    @objc private func keyboardLeaves() {
        timesKeyboardLeft += 1
    }

    private func show(_ screen: some View) throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: screen.environment(DayClock()))
        window.makeKeyAndVisible()
    }

    private func fields(in view: UIView) -> [CaretEndTextField] {
        view.subviews.flatMap { sub in (sub as? CaretEndTextField).map { [$0] } ?? fields(in: sub) }
            .sorted { bottom(of: $0) < bottom(of: $1) }
    }

    private func textFields(in view: UIView) -> [UITextField] {
        view.subviews.flatMap { sub in (sub as? UITextField).map { [$0] } ?? textFields(in: sub) }
    }

    private func pressReturn() throws {
        let field = try XCTUnwrap(textFields(in: window).first(where: \.isFirstResponder))
        _ = field.delegate?.textFieldShouldReturn?(field)
    }

    private func letTheAppHearWhichFieldHasTheFocus() async {
        await Task { @MainActor in }.value
    }

    private func waitForTheFirstKeyboardOfThePhone() async throws {
        guard !Self.keyboardHasComeUp else { return }
        try show(TwoNumbers(focus: FocusedRow()))
        await pollUntil(timeout: 90) { self.keyboardTop != nil }
        _ = try XCTUnwrap(keyboardTop, "The keyboard does not come up on this simulator. Run scripts/prepare-simulator.sh " +
            "with its UDID: a new simulator takes the Mac's keyboard for its own and hides the one on the screen.")
        Self.keyboardHasComeUp = true
        window.endEditing(true)
        await pollUntil(timeout: 10) { self.keyboardTop == nil }
        window.isHidden = true
        timesKeyboardLeft = 0
    }

    private func waitForTheKeyboard() async throws {
        await pollUntil(timeout: 10) { self.keyboardTop != nil }
        _ = try XCTUnwrap(keyboardTop, "The keyboard did not come up.")
    }

    private func showNumbersOfAProduct() async throws {
        try show(ProductFormView(prefill: ProductPrefill(name: "Cookies"), uid: "u", onSaved: { _ in }, onLeave: {}, onClose: {}))
        try await waitForTheKeyboard()
        let name = try XCTUnwrap(textFields(in: window).first(where: \.isFirstResponder))
        try pressReturn()
        await pollUntil(timeout: 10) { !name.isFirstResponder }
        await letTheAppHearWhichFieldHasTheFocus()
        try pressReturn()
        await pollUntil(timeout: 10) { self.fields(in: self.window).first?.isFirstResponder == true }
    }

    private func bottom(of field: UIView) -> CGFloat {
        field.convert(field.bounds, to: nil).maxY
    }

    private func isAboveTheBar(_ field: UIView, height: CGFloat) -> Bool {
        guard let keyboardTop else { return false }
        return field.isFirstResponder && bottom(of: field) <= keyboardTop - height
    }

    private func type(in field: UIView, above height: CGFloat) async {
        field.becomeFirstResponder()
        await pollUntil(timeout: 10) { self.isAboveTheBar(field, height: height) }
        XCTAssertTrue(isAboveTheBar(field, height: height), "bottom \(bottom(of: field)), keyboard \(keyboardTop ?? -1)")
    }

    func test_eachNumberOfAProduct_staysAboveTheBar_whileItIsTyped() async throws {
        try await showNumbersOfAProduct()
        for index in 0..<4 {
            await type(in: fields(in: window)[index], above: Self.barWithRoundButtons)
        }
    }

    func test_keyboardStays_whenTheProductFormGoesOnToTheNumbers() async throws {
        try await showNumbersOfAProduct()
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(fields(in: window).count, 4)
        XCTAssertTrue(fields(in: window)[0].isFirstResponder)
        XCTAssertEqual(timesKeyboardLeft, 0)
    }

    func test_keyboardStays_whenFocusMovesToAnotherNumber() async throws {
        let focus = FocusedRow()
        try show(TwoNumbers(focus: focus))
        try await waitForTheKeyboard()

        focus.index = 1
        await pollUntil(timeout: 10) { self.fields(in: self.window)[1].isFirstResponder }
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(fields(in: window)[1].isFirstResponder)
        XCTAssertEqual(timesKeyboardLeft, 0)

        focus.index = nil
        await pollUntil(timeout: 10) { self.timesKeyboardLeft == 1 }
        XCTAssertEqual(timesKeyboardLeft, 1)
    }

    func test_lowAmountInALongList_staysAboveTheBar_whileItIsTyped() async throws {
        let items = (0..<14).map { CartItem.food(.makeMockOwnLibrary(foodId: "f\($0)", name: "Product \($0)")) }
        try show(AmountsView(items: items, meal: .lunch, uid: "u", day: .today(at: .now), route: .constant([.amounts(items)])) {})
        try await waitForTheKeyboard()
        await type(in: fields(in: window)[13], above: Self.barWithAddButton)

        window.endEditing(true)
        await pollUntil(timeout: 10) { self.keyboardTop == nil }
        let visible = fields(in: window).filter { bottom(of: $0) < window.bounds.height - 120 }
        await type(in: try XCTUnwrap(visible.last), above: Self.barWithAddButton)
    }
}
