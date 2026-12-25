import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class HintShownTests: BaseTestCase {

    @Observable
    final nonisolated class Model {
        var hint: FormHint?
        @ObservationIgnored var isShown: Bool?
    }

    private struct Header: View {
        let model: Model
        @Environment(\.isHintShown) private var isHintShown

        var body: some View {
            Color.clear.onChange(of: isHintShown, initial: true) { _, isShown in
                model.isShown = isShown
            }
        }
    }

    private struct Screen: View {
        @Bindable var model: Model

        var body: some View {
            Header(model: model).hintToast($model.hint)
        }
    }

    private var window: UIWindow!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    override func tearDown() async throws {
        window?.rootViewController = nil
        window?.isHidden = true
        window = nil
        try await super.tearDown()
    }

    func test_theHeaderKnowsOfAHint_untilItGoesByItself() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let model = Model()
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Screen(model: model))
        window.makeKeyAndVisible()
        await pollUntil(timeout: 5) { model.isShown == false }

        model.hint = .problem("Enter a name")
        await pollUntil(timeout: 2) { model.isShown == true }

        await pollUntil(timeout: 6) { model.isShown == false }
        XCTAssertNil(model.hint)
    }
}
