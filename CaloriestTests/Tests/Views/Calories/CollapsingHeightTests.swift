import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class CollapsingHeightTests: BaseTestCase {

    private func section(rows: Int, collapsed: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { _ in Color.clear.frame(height: 50) }
        }
        .sectionCollapse(collapsed: collapsed)
    }

    private func height(of host: UIHostingController<some View>) -> CGFloat {
        host.sizeThatFits(in: CGSize(width: 300, height: 1000)).height
    }

    func test_sectionThatHadOneRow_takesTheHeightOfAllFour_atOnce() {
        let host = UIHostingController(rootView: section(rows: 1, collapsed: false))
        XCTAssertEqual(height(of: host), 50, accuracy: 0.5)

        host.rootView = section(rows: 0, collapsed: false)
        XCTAssertEqual(height(of: host), 0, accuracy: 0.5)

        host.rootView = section(rows: 4, collapsed: false)
        XCTAssertEqual(height(of: host), 200, accuracy: 0.5)
    }

    func test_closedSection_takesNoRoom_whateverIsAddedToIt() {
        XCTAssertEqual(height(of: UIHostingController(rootView: section(rows: 4, collapsed: true))), 0, accuracy: 0.5)
    }

    func test_deletedRow_takesNoRoom() {
        let row = Color.clear.frame(height: 50)
        XCTAssertEqual(height(of: UIHostingController(rootView: row.collapsibleHeight(collapsed: true))), 0, accuracy: 0.5)
        XCTAssertEqual(height(of: UIHostingController(rootView: row.collapsibleHeight(collapsed: false))), 50, accuracy: 0.5)
    }
}
