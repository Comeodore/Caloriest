import XCTest
@testable import Caloriest

final nonisolated class CenteredTitleLayoutTests: XCTestCase {

    private let bounds = CGRect(x: 0, y: 0, width: 340, height: 44)

    func test_shortTitle_staysInTheMiddle() {
        let room = CenteredTitleLayout.room(in: bounds, leading: 80, trailing: 60, gap: 4)

        XCTAssertEqual(CenteredTitleLayout.titleCenter(in: bounds, room: room, titleWidth: 100), 170)
    }

    func test_titleThatWouldTouchTheLeadingButton_movesAside() {
        let room = CenteredTitleLayout.room(in: bounds, leading: 100, trailing: 0, gap: 4)
        let center = CenteredTitleLayout.titleCenter(in: bounds, room: room, titleWidth: 200)

        XCTAssertEqual(center - 100, 104)
    }

    func test_titleWiderThanTheRoom_fillsTheRoomAndNoMore() {
        let room = CenteredTitleLayout.room(in: bounds, leading: 100, trailing: 80, gap: 4)
        let center = CenteredTitleLayout.titleCenter(in: bounds, room: room, titleWidth: 400)

        XCTAssertEqual(room.width, 152)
        XCTAssertEqual(center, 180)
    }
}
