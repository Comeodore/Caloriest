import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class SteadyScrollViewTests: BaseTestCase {

    private static let rowHeight: CGFloat = 60
    private static let strip: CGFloat = 44
    private static let open = ListRoom(top: strip, bottom: 68)

    @Observable
    final nonisolated class Model {
        var picked: Int?
        var room = ListRoom()
    }

    private final class Marker: UIView {}

    private struct RowMarker: UIViewRepresentable {
        let row: Int

        func makeUIView(context _: Context) -> Marker {
            let view = Marker()
            view.tag = row
            return view
        }

        func updateUIView(_: Marker, context _: Context) {}
    }

    private struct Screen: View {
        let model: Model

        var body: some View {
            SteadyScrollView(room: model.room, isInFront: true, closesAtOnce: false) {
                VStack(spacing: 0) {
                    ForEach(0..<40, id: \.self) { row in
                        RowMarker(row: row)
                            .frame(height: SteadyScrollViewTests.rowHeight)
                            .shownWholeWhenPicked(model.picked == row)
                    }
                }
            }
            .frame(width: 300, height: 400)
        }
    }

    private var window: UIWindow!
    private var model: Model!
    private var list: UIScrollView!

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = true
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        model = Model()
        window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Screen(model: model))
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        await pollUntil(timeout: 5) {
            self.window.descendants(of: UIScrollView.self).first?.contentSize.height == 40 * Self.rowHeight
        }
        list = try XCTUnwrap(window.descendants(of: UIScrollView.self).first)
    }

    override func tearDown() async throws {
        window.rootViewController = nil
        window.isHidden = true
        window = nil
        model = nil
        list = nil
        try await super.tearDown()
    }

    private func top(ofRow row: Int) throws -> CGFloat {
        let marker = try XCTUnwrap(list.descendants(of: Marker.self).first { $0.tag == row })
        return marker.convert(marker.bounds, to: list.superview).minY - list.frame.minY
    }

    private func pick(_ row: Int, room: ListRoom) async {
        let height = list.contentSize.height
        model.picked = row
        model.room = room
        await pollUntil(timeout: 5) { self.list.contentSize.height != height }
    }

    private func assertStays(_ row: Int, at expected: CGFloat, for seconds: Double, line: UInt = #line) async throws {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            XCTAssertEqual(try top(ofRow: row), expected, accuracy: 0.5, line: line)
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    func test_firstPick_leavesTheRowWhereItWas() async throws {
        list.contentOffset.y = 500
        let before = try top(ofRow: 10)
        XCTAssertEqual(before, 100, accuracy: 0.5)

        await pick(10, room: Self.open)

        try await assertStays(10, at: before, for: 0.6)
    }

    func test_firstPick_atTheTopOfTheList_leavesARowBelowTheStripWhereItWas() async throws {
        await pick(2, room: Self.open)

        try await assertStays(2, at: 120, for: 0.6)
    }

    func test_firstPick_ofARowThatWouldBeUnderTheStrip_movesItOnlyAsFarAsNeeded() async throws {
        list.contentOffset.y = 580
        XCTAssertEqual(try top(ofRow: 10), 20, accuracy: 0.5)

        await pick(10, room: Self.open)

        await pollUntil(timeout: 5) { (try? self.top(ofRow: 10)).map { abs($0 - Self.strip) < 0.5 } == true }
        try await assertStays(10, at: Self.strip, for: 0.3)
    }

    func test_lastUnpick_inTheMiddleOfTheList_leavesTheRowWhereItWas() async throws {
        list.contentOffset.y = 500
        await pick(10, room: Self.open)
        try await assertStays(10, at: 100, for: 0.3)

        let height = list.contentSize.height
        model.picked = nil
        model.room = ListRoom()
        await pollUntil(timeout: 5) { self.list.contentSize.height != height }

        try await assertStays(10, at: 100, for: 0.6)
    }

    func test_lastUnpick_atTheTopOfTheList_doesNotPullTheRowFromUnderTheFinger() async throws {
        await pick(2, room: Self.open)
        try await assertStays(2, at: 120, for: 0.3)
        list.contentOffset.y = 0
        XCTAssertEqual(try top(ofRow: 2), 164, accuracy: 0.5)

        model.picked = nil
        model.room = ListRoom()

        try await assertStays(2, at: 164, for: 0.6)
    }
}
