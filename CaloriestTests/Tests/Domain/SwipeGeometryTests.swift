import XCTest
@testable import Caloriest

@MainActor
final class SwipeGeometryTests: BaseTestCase {

    private static let width: CGFloat = 400

    private func release(
        _ travel: CGFloat, speed: CGFloat = 0, width: CGFloat = SwipeGeometryTests.width, isOpen: Bool = false
    ) -> SwipeGeometry.Release {
        SwipeGeometry.release(travel: travel, speed: speed, width: width, isOpen: isOpen)
    }

    func test_flick_isDecidedBy500PointsASecond_bothWays() {
        XCTAssertEqual(release(0, speed: -500), .open)
        XCTAssertEqual(release(0, speed: -499), .close)
        XCTAssertEqual(release(-100, speed: 500), .close)
        XCTAssertEqual(release(-100, speed: 499), .open)
        XCTAssertEqual(release(0, speed: 500, isOpen: true), .close)
        XCTAssertEqual(release(0, speed: 499, isOpen: true), .open)
    }

    func test_fullSwipe_stillMovingAt2000PointsASecond_onlyOpens() {
        XCTAssertEqual(release(-300, speed: -2000), .open)
        XCTAssertEqual(release(-400, speed: -9000), .open)
        XCTAssertEqual(release(-300, speed: -1999), .delete)
    }

    func test_closedRow_doesNotGoToTheRight() {
        XCTAssertEqual(SwipeGeometry.finger(travel: 40, isOpen: false), 0)
        XCTAssertEqual(SwipeGeometry.finger(travel: 200, isOpen: true), 0)
        XCTAssertEqual(SwipeGeometry.finger(travel: 40, isOpen: true), -44)
    }
}
