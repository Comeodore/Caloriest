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
        var isSectionClosed = false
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
                .sectionCollapse(collapsed: model.isSectionClosed)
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
        await pollUntil(timeout: 5) { model.swipe.follow == 0 && model.swipe.stretch == 0 && !model.swipe.isStretched && !model.swipe.isOpen }
    }

    func test_undo_afterAFullSwipe_bringsBackAWholeRow() async throws {
        let (model, swipe) = await showRow()
        swipe.follow(-250)
        swipe.settle(-250, speed: 0) { model.isDeleted = true }
        XCTAssertTrue(model.isDeleted)

        try await assertComesBackWhole(model)
    }

    func test_rowOfAClosedSection_takesNoSwipe() async {
        let (model, _) = await showRow()
        func takesSwipe() -> Bool {
            let lists = window.descendants(of: UIScrollView.self)
            return lists.contains { $0.gestureRecognizers?.contains { $0 is SidewaysPanRecognizer } == true }
        }
        XCTAssertTrue(takesSwipe())

        model.isSectionClosed = true
        await pollUntil(timeout: 5) { !takesSwipe() }

        model.isSectionClosed = false
        await pollUntil(timeout: 5) { takesSwipe() }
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
