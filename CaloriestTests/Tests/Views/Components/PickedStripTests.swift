import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class PickedStripTests: BaseTestCase {

    private struct Item: Identifiable {
        let id: Int
    }

    @Observable
    final nonisolated class Model {
        var count: Int

        init(count: Int) {
            self.count = count
        }
    }

    private struct Screen: View {
        let model: Model

        var body: some View {
            PickedStrip(items: (0..<model.count).map(Item.init)) { _ in
                Color.clear.frame(width: 100, height: 34)
            }
            .frame(width: 375)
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

    private func height(of count: Int) -> CGFloat {
        UIHostingController(rootView: Screen(model: Model(count: count)))
            .sizeThatFits(in: CGSize(width: 375, height: 800)).height
    }

    func test_strip_isOneLineHigh_howeverManyItems_andAbsentWithNone() {
        XCTAssertEqual(height(of: 0), 0)
        XCTAssertEqual(height(of: 1), 44)
        XCTAssertEqual(height(of: 30), 44)
    }

    private func showsItsEnd(_ line: UIScrollView) -> Bool {
        line.contentSize.width > line.bounds.width
            && abs(line.contentOffset.x - (line.contentSize.width - line.bounds.width)) < 1
    }

    func test_strip_showsTheNewestItem_whenOneIsAdded() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let model = Model(count: 8)
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Screen(model: model))
        window.makeKeyAndVisible()
        await pollUntil(timeout: 5) { self.window.descendants(of: UIScrollView.self).first.map(self.showsItsEnd) == true }
        let line = try XCTUnwrap(window.descendants(of: UIScrollView.self).first)
        line.contentOffset.x = 0
        let width = line.contentSize.width

        model.count = 9

        await pollUntil(timeout: 5) { line.contentSize.width > width + 100 && self.showsItsEnd(line) }
    }
}
