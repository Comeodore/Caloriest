import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class SwipeToDeleteTests: BaseTestCase {

    private struct Item: Identifiable {
        let id: Int
    }

    @Observable
    final nonisolated class Model {
        var swipe = RowSwipe()
        var isDeleted = false
    }

    private struct Screen: View {
        @Bindable var model: Model

        var body: some View {
            ScrollView {
                CollapsingRows(items: [Item(id: 0)], isDeleted: { _ in model.isDeleted }) { _ in
                    Color.clear
                        .frame(height: 60)
                        .swipeToDelete($model.swipe) { model.isDeleted = true }
                }
            }
            .frame(width: 300, height: 400)
        }
    }

    private var window: UIWindow!

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
    }

    override func tearDown() async throws {
        window.rootViewController = nil
        window.isHidden = true
        window = nil
        try await super.tearDown()
    }

    private func showRow() async -> (Model, Binding<RowSwipe>) {
        let model = Model()
        window.rootViewController = UIHostingController(rootView: Screen(model: model))
        window.makeKeyAndVisible()
        await pollUntil(timeout: 5) { model.swipe.width == 300 }
        return (model, Binding(get: { model.swipe }, set: { model.swipe = $0 }))
    }

    private func assertComesBackWhole(_ model: Model) async throws {
        try await Task.sleep(for: .milliseconds(400))
        model.isDeleted = false
        await pollUntil(timeout: 5) { model.swipe.offset == 0 && !model.swipe.isStretched && !model.swipe.isOpen }
    }

    func test_undo_afterAFullSwipe_bringsBackAWholeRow() async throws {
        let (model, swipe) = await showRow()
        swipe.follow(-250)
        swipe.settle(-250, speed: 0) { model.isDeleted = true }
        XCTAssertTrue(model.isDeleted)

        try await assertComesBackWhole(model)
    }

    func test_undo_afterTheDeleteButton_bringsBackAWholeRow() async throws {
        let (model, swipe) = await showRow()
        swipe.settle(-84, speed: 0) { XCTFail("a swipe that only opens deletes nothing") }
        XCTAssertTrue(model.swipe.isOpen)
        swipe.leave()
        model.isDeleted = true

        try await assertComesBackWhole(model)
    }

    func test_tapOnARow_actsOnlyWhenTheRowIsClosed() {
        let model = Model()
        model.swipe.width = 300
        let swipe = Binding(get: { model.swipe }, set: { model.swipe = $0 })
        var actions = 0
        model.swipe.settle(at: -84)

        swipe.tap { actions += 1 }
        XCTAssertEqual(actions, 0)
        XCTAssertFalse(model.swipe.isOpen)

        swipe.tap { actions += 1 }
        XCTAssertEqual(actions, 1)
    }
}
