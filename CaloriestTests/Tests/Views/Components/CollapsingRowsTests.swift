import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class CollapsingRowsTests: BaseTestCase {

    private struct Item: Identifiable {
        let id: Int
    }

    private func height(of count: Int, deleted: Set<Int>) -> CGFloat {
        let list = VStack(spacing: 0) {
            CollapsingRows(items: (0..<count).map(Item.init), isDeleted: { deleted.contains($0.id) }) { _ in
                Color.clear.frame(height: 50)
            }
        }
        return UIHostingController(rootView: list).sizeThatFits(in: CGSize(width: 300, height: 1000)).height
    }

    func test_deletedRowsStayInTheList_butTakeNoRoom() {
        XCTAssertEqual(height(of: 4, deleted: []), 200, accuracy: 0.5)
        XCTAssertEqual(height(of: 4, deleted: [1]), 150, accuracy: 0.5)
        XCTAssertEqual(height(of: 4, deleted: [0, 3]), 100, accuracy: 0.5)
    }
}
